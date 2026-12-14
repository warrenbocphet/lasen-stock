// LASEN Stock Control — Cloud Functions.
import { initializeApp } from "firebase-admin/app";
import { getFirestore, FieldValue, Timestamp } from "firebase-admin/firestore";
import { getStorage } from "firebase-admin/storage";
import { onDocumentWritten, onDocumentCreated } from "firebase-functions/v2/firestore";
import { defineSecret, defineString, defineInt } from "firebase-functions/params";
import { setGlobalOptions } from "firebase-functions/v2";
import { logger } from "firebase-functions";
import { processLines, matchSupplier, findDuplicate, normaliseRawText, type ItemInfo, type ReadInvoice } from "./invoice/postprocess";
import { readWithClaude, fakeRead, buildPrompt, type Page } from "./invoice/reader";
import { notify } from "./push";

initializeApp();
// Callable functions only accept requests from the genuine app (App Check with Apple App Attest).
// The emulator has no App Check, so it is off there. The invoice trigger is protected by App Check
// enforcement on Firestore/Storage instead (Firebase console), since triggers have no caller.
setGlobalOptions({ region: "australia-southeast1", enforceAppCheck: process.env.FUNCTIONS_EMULATOR !== "true" });

/** Set with `firebase functions:secrets:set ANTHROPIC_API_KEY`. Only the server ever sees it. */
const ANTHROPIC_API_KEY = defineSecret("ANTHROPIC_API_KEY");
/** Changeable without an app update. */
const INVOICE_MODEL = defineString("INVOICE_MODEL", { default: "claude-sonnet-5-5" });
/** Caps spending if something goes wrong. */
const DAILY_SCAN_LIMIT = defineInt("DAILY_SCAN_LIMIT", { default: 60 });

const isEmulator = () => process.env.FUNCTIONS_EMULATOR === "true";

/**
 * Reads an invoice when the app marks it "queued" (pages uploaded). Sets "reading", asks Claude,
 * applies the deterministic rules, writes lines (everyone) and prices (owner only), then "ready".
 */
export const readInvoice = onDocumentWritten(
  { document: "restaurants/{rid}/invoices/{invoiceId}", secrets: [ANTHROPIC_API_KEY], timeoutSeconds: 300, memory: "1GiB" },
  async (event) => {
    const after = event.data?.after.data();
    const before = event.data?.before.data();
    if (!after || after.status !== "queued" || before?.status === "queued") return;
    const { rid, invoiceId } = event.params;
    const db = getFirestore();
    const r = db.doc(`restaurants/${rid}`);
    const invRef = r.collection("invoices").doc(invoiceId);
    const today = new Date().toISOString().slice(0, 10);

    // Claim the job once, and enforce the daily limit.
    const claimed = await db.runTransaction(async (tx) => {
      const [inv, rest] = await Promise.all([tx.get(invRef), tx.get(r)]);
      if (inv.data()?.status !== "queued") return "skip";
      const used = (rest.data()?.scanCounts?.[today] as number | undefined) ?? 0;
      if (used >= DAILY_SCAN_LIMIT.value()) {
        tx.update(invRef, { status: "failed", failureReason: "Daily scan limit reached. Try again tomorrow." });
        return "limit";
      }
      tx.update(invRef, { status: "reading", readStartedAt: FieldValue.serverTimestamp() });
      tx.set(r, { scanCounts: { [today]: used + 1 } }, { merge: true });
      return "go";
    });
    if (claimed !== "go") return;

    try {
      const pagePaths: string[] = (after.pagePaths ?? []).filter((p: string) => p.startsWith(`restaurants/${rid}/invoices/${invoiceId}/`));
      if (!pagePaths.length) throw new UserFacing("No pages were uploaded. Scan again.");
      const bucket = getStorage().bucket();
      const pages: Page[] = await Promise.all(pagePaths.map(async (p) => {
        const [data] = await bucket.file(p).download();
        return { data, mediaType: p.endsWith(".pdf") ? "application/pdf" : "image/jpeg" } as Page;
      }));

      const [itemsSnap, suppliersSnap, memorySnap, pricesSnap, restSnap] = await Promise.all([
        r.collection("items").get(), r.collection("suppliers").get(), r.collection("invoiceMatches").get(),
        r.collection("prices").get(), r.get(),
      ]);
      const items: ItemInfo[] = itemsSnap.docs.filter((d) => !d.data().deletedAt).map((d) => ({
        id: d.id, name: d.data().name, unit: d.data().unit, packs: d.data().packs ?? [],
      }));
      const suppliers = suppliersSnap.docs.filter((d) => !d.data().deletedAt).map((d) => ({ id: d.id, name: d.data().name as string }));
      const currentPrices: Record<string, number> = {};
      pricesSnap.docs.forEach((d) => { if (typeof d.data().pricePerUnit === "number") currentPrices[d.id] = d.data().pricePerUnit; });

      let read: ReadInvoice;
      const key = (() => { try { return ANTHROPIC_API_KEY.value(); } catch { return ""; } })();
      if (!key) {
        if (!isEmulator()) throw new Error("ANTHROPIC_API_KEY is not set");
        logger.warn("Emulator without ANTHROPIC_API_KEY: using the fake reader");
        read = fakeRead(items);
      } else {
        const prompt = buildPrompt(items, suppliers.map((s) => s.name));
        try {
          read = await readWithClaude(key, INVOICE_MODEL.value(), pages, prompt);
        } catch (e) {
          logger.warn("First read failed, retrying once", { error: String(e) });
          read = await readWithClaude(key, INVOICE_MODEL.value(), pages, prompt);
        }
      }
      if (!read.lines.length) throw new UserFacing("No lines found. Try a clearer, flatter photo.");

      const supplierId = (after.supplierId as string | undefined) ?? matchSupplier(read.supplier_name, suppliers);
      const memory = memorySnap.docs.map((d) => d.data()).filter((m) => m.supplierId === supplierId)
        .map((m) => ({ rawNorm: m.rawNorm as string, itemId: m.itemId as string, packName: (m.packName as string | null) ?? null }));
      const { lines, prices } = processLines(read, {
        items, memory, currentPrices, priceAlertPct: (restSnap.data()?.priceAlertPct as number | undefined) ?? 5,
      });

      let duplicateOf: string | null = null;
      if (supplierId) {
        const others = await r.collection("invoices").where("supplierId", "==", supplierId).limit(300).get();
        const totals = await r.collection("invoicePrices").where("kind", "==", "total").get();
        const totalById = new Map(totals.docs.map((d) => [d.data().invoiceId as string, d.data().total as number | null]));
        duplicateOf = findDuplicate(
          { id: invoiceId, supplierId, invoiceNumber: read.invoice_number, invoiceDate: read.invoice_date, total: read.total },
          others.docs.map((d) => ({ id: d.id, supplierId: d.data().supplierId ?? null, invoiceNumber: d.data().invoiceNumber ?? null,
            invoiceDate: d.data().invoiceDate ?? null, total: totalById.get(d.id) ?? null, status: d.data().status })),
        );
      }

      const batch = db.batch();
      for (const l of lines) {
        batch.set(r.collection("invoiceLines").doc(`${invoiceId}_${String(l.index).padStart(3, "0")}`), {
          invoiceId, index: l.index, rawText: l.rawText, rawNorm: normaliseRawText(l.rawText), lineType: l.lineType,
          matchedItemId: l.matchedItemId, resolution: l.resolution, qtyOnInvoice: l.qtyOnInvoice, packName: l.packName,
          qtyInItemUnit: l.qtyInItemUnit, checkNote: l.checkNote, page: l.page, fromMemory: l.fromMemory,
        });
      }
      for (const p of prices) {
        batch.set(r.collection("invoicePrices").doc(`${invoiceId}_${String(p.index).padStart(3, "0")}`), {
          kind: "line", invoiceId, ...p,
        });
      }
      batch.set(r.collection("invoicePrices").doc(`${invoiceId}_total`), {
        kind: "total", invoiceId, total: read.total, pricesInclGst: read.prices_incl_gst,
      });
      batch.update(invRef, {
        status: "ready",
        supplierId: supplierId ?? null,
        supplierName: suppliers.find((s) => s.id === supplierId)?.name ?? read.supplier_name ?? null,
        invoiceNumber: read.invoice_number,
        invoiceDate: read.invoice_date,
        lineCount: lines.length,
        duplicateOf,
        readAt: FieldValue.serverTimestamp(),
        model: key ? INVOICE_MODEL.value() : "fake (emulator)",
      });
      await batch.commit();

      if (after.scannedBy) {
        const name = suppliers.find((s) => s.id === supplierId)?.name ?? read.supplier_name ?? "a supplier";
        await notify(rid, "invoiceReady", { uids: [after.scannedBy] }, {
          title: "Invoice ready", body: `Invoice from ${name} is ready to check`, data: { invoiceId, tab: "count" },
        });
      }
    } catch (e) {
      logger.error("Invoice reading failed", { rid, invoiceId, error: String(e) });
      await invRef.update({
        status: "failed",
        failureReason: e instanceof UserFacing ? e.message : "Couldn't read this invoice. Try a clearer, flatter photo.",
        failedAt: Timestamp.now(),
      });
    }
  },
);

class UserFacing extends Error {}

/** "Prep issue: Beef Pho stock · Equipment" to Owners (spec §9). */
export const notifyPrepIssue = onDocumentCreated("restaurants/{rid}/prepIssues/{issueId}", async (event) => {
  const d = event.data?.data();
  if (!d) return;
  const label: Record<string, string> = { out_of_ingredient: "Out of an ingredient", equipment: "Equipment", other: "Other" };
  await notify(event.params.rid, "prepIssue", { ownersOnly: true }, {
    title: "Prep issue", body: `Prep issue: ${d.taskTitle} · ${label[d.type] ?? "Other"}`,
    data: { issueId: event.params.issueId, tab: "prep" },
  });
});

export { squareConnectUrl, squareOAuthCallback, squareLocations, squareSetLocation, squareDisconnect,
  squareSyncNow, squareDailySync, missingCloseReminder } from "./square/functions";

export { inviteStaff, setRole, removeAccess, restoreAccess, deleteMyAccount, setMyPin,
  enableSharedDevice, disableSharedDevice, unlockWithPin, requestPasswordEmail } from "./accounts/functions";
