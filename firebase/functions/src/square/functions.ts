// Square connection and daily sales sync (spec §10.9, §10.10), and the missing-closing reminder (spec §9).
// Tokens live in serverSecrets/{rid}, a collection the app can never read (not in firestore.rules).
import { getFirestore, FieldValue } from "firebase-admin/firestore";
import { onCall, onRequest, HttpsError, type CallableRequest } from "firebase-functions/v2/https";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { defineSecret, defineString } from "firebase-functions/params";
import { logger } from "firebase-functions";
import { randomBytes } from "node:crypto";
import { aggregateOrders, tradingDayBounds, tradingDateAt, addDays, missingClosing, shortDate, type SquareOrder } from "./logic";
import { notify } from "../push";

const SQUARE_CLIENT_ID = defineString("SQUARE_CLIENT_ID", { default: "" });
const SQUARE_CLIENT_SECRET = defineSecret("SQUARE_CLIENT_SECRET");
const SQUARE_API_VERSION = defineString("SQUARE_API_VERSION", { default: "2025-10-16" });
/** The public URL of squareOAuthCallback, registered as the redirect URL in the Square Developer app. */
const SQUARE_REDIRECT_URL = defineString("SQUARE_REDIRECT_URL", { default: "" });

const SQUARE = "https://connect.squareup.com";

/** Only an active Owner may call these. Returns the restaurant id. */
async function requireOwner(req: CallableRequest): Promise<string> {
  const uid = req.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Sign in first.");
  const db = getFirestore();
  const idx = await db.doc(`userIndex/${uid}`).get();
  const rid = idx.data()?.restaurantId as string | undefined;
  if (!rid) throw new HttpsError("permission-denied", "No restaurant.");
  const m = (await db.doc(`restaurants/${rid}/members/${uid}`).get()).data();
  if (m?.role !== "owner" || m?.status !== "active") throw new HttpsError("permission-denied", "Owner only.");
  return rid;
}

async function squareFetch(token: string, path: string, body?: unknown): Promise<any> {
  const res = await fetch(SQUARE + path, {
    method: body ? "POST" : "GET",
    headers: { Authorization: `Bearer ${token}`, "Square-Version": SQUARE_API_VERSION.value(), "Content-Type": "application/json" },
    body: body ? JSON.stringify(body) : undefined,
  });
  const json: any = await res.json();
  if (!res.ok) throw new Error(`Square ${path} ${res.status}: ${JSON.stringify(json.errors ?? json).slice(0, 300)}`);
  return json;
}

/** A valid access token, refreshed when it expires within 7 days (Square tokens last 30 days). */
async function accessToken(rid: string): Promise<string | null> {
  const db = getFirestore();
  const ref = db.doc(`serverSecrets/${rid}`);
  const s = (await ref.get()).data()?.square;
  if (!s?.accessToken) return null;
  const expires = Date.parse(s.expiresAt ?? "");
  if (expires && expires - Date.now() < 7 * 86400_000 && s.refreshToken) {
    const res = await fetch(`${SQUARE}/oauth2/token`, {
      method: "POST", headers: { "Content-Type": "application/json", "Square-Version": SQUARE_API_VERSION.value() },
      body: JSON.stringify({ client_id: SQUARE_CLIENT_ID.value(), client_secret: SQUARE_CLIENT_SECRET.value(),
        grant_type: "refresh_token", refresh_token: s.refreshToken }),
    });
    const t: any = await res.json();
    if (res.ok && t.access_token) {
      await ref.set({ square: { accessToken: t.access_token, refreshToken: t.refresh_token ?? s.refreshToken, expiresAt: t.expires_at } }, { merge: true });
      return t.access_token;
    }
    logger.warn("Square token refresh failed", { rid });
  }
  return s.accessToken;
}

/** Step 1: the app opens this URL in Safari; the Owner approves in Square. */
export const squareConnectUrl = onCall(async (req) => {
  const rid = await requireOwner(req);
  if (!SQUARE_CLIENT_ID.value() || !SQUARE_REDIRECT_URL.value()) {
    throw new HttpsError("failed-precondition", "Square isn't set up on the server yet.");
  }
  const state = randomBytes(16).toString("hex");
  await getFirestore().doc(`serverState/${state}`).set({ rid, uid: req.auth!.uid, createdAt: FieldValue.serverTimestamp() });
  const url = new URL(`${SQUARE}/oauth2/authorize`);
  url.searchParams.set("client_id", SQUARE_CLIENT_ID.value());
  url.searchParams.set("scope", "ORDERS_READ ITEMS_READ MERCHANT_PROFILE_READ");
  url.searchParams.set("session", "false");
  url.searchParams.set("state", state);
  url.searchParams.set("redirect_uri", SQUARE_REDIRECT_URL.value());
  return { url: url.toString() };
});

/** Step 2: Square redirects here with a code; tokens are stored server-side only. */
export const squareOAuthCallback = onRequest({ secrets: [SQUARE_CLIENT_SECRET] }, async (req, res) => {
  const { code, state } = req.query as { code?: string; state?: string };
  const db = getFirestore();
  const stateDoc = state ? await db.doc(`serverState/${state}`).get() : null;
  const rid = stateDoc?.data()?.rid as string | undefined;
  if (!code || !rid) {
    res.status(400).send("This link has expired. Go back to the app and tap Connect Square again.");
    return;
  }
  await stateDoc!.ref.delete();
  const r = await fetch(`${SQUARE}/oauth2/token`, {
    method: "POST", headers: { "Content-Type": "application/json", "Square-Version": SQUARE_API_VERSION.value() },
    body: JSON.stringify({ client_id: SQUARE_CLIENT_ID.value(), client_secret: SQUARE_CLIENT_SECRET.value(), code,
      grant_type: "authorization_code", redirect_uri: SQUARE_REDIRECT_URL.value() }),
  });
  const t: any = await r.json();
  if (!r.ok || !t.access_token) {
    logger.error("Square token exchange failed", { rid, status: r.status });
    res.status(502).send("Square didn't accept the connection. Go back to the app and try again.");
    return;
  }
  await db.doc(`serverSecrets/${rid}`).set({ square: { accessToken: t.access_token, refreshToken: t.refresh_token,
    expiresAt: t.expires_at, merchantId: t.merchant_id } }, { merge: true });
  await db.doc(`restaurants/${rid}`).set({ squareConnectedAt: FieldValue.serverTimestamp() }, { merge: true });
  res.redirect("lasenstock://square-connected");
});

/** Locations of the connected Square account (the account also has another business). */
export const squareLocations = onCall({ secrets: [SQUARE_CLIENT_SECRET] }, async (req) => {
  const rid = await requireOwner(req);
  const token = await accessToken(rid);
  if (!token) throw new HttpsError("failed-precondition", "Square is not connected.");
  const json = await squareFetch(token, "/v2/locations");
  return { locations: (json.locations ?? []).filter((l: any) => l.status === "ACTIVE")
    .map((l: any) => ({ id: l.id, name: l.name, address: l.address?.locality ?? "", timeZone: l.timezone })) };
});

export const squareSetLocation = onCall(async (req) => {
  const rid = await requireOwner(req);
  const { locationId, locationName } = req.data as { locationId?: string; locationName?: string };
  if (!locationId) throw new HttpsError("invalid-argument", "Choose a location.");
  await getFirestore().doc(`restaurants/${rid}`).set({ squareLocationId: locationId, squareLocationName: locationName ?? null }, { merge: true });
  return { ok: true };
});

export const squareDisconnect = onCall({ secrets: [SQUARE_CLIENT_SECRET] }, async (req) => {
  const rid = await requireOwner(req);
  const db = getFirestore();
  const token = await accessToken(rid);
  if (token && SQUARE_CLIENT_ID.value()) {
    await fetch(`${SQUARE}/oauth2/revoke`, {
      method: "POST",
      headers: { Authorization: `Client ${SQUARE_CLIENT_SECRET.value()}`, "Content-Type": "application/json", "Square-Version": SQUARE_API_VERSION.value() },
      body: JSON.stringify({ client_id: SQUARE_CLIENT_ID.value(), access_token: token }),
    }).catch(() => undefined);
  }
  await db.doc(`serverSecrets/${rid}`).set({ square: FieldValue.delete() }, { merge: true });
  await db.doc(`restaurants/${rid}`).set({ squareConnectedAt: null, squareLocationId: null, squareLastSyncAt: null }, { merge: true });
  return { ok: true };
});

/** Pulls completed orders for each trading day and writes sales + quantities sold. */
async function syncRestaurant(rid: string, days: number): Promise<number> {
  const db = getFirestore();
  const r = (await db.doc(`restaurants/${rid}`).get()).data() ?? {};
  const locationId = r.squareLocationId as string | undefined;
  const token = await accessToken(rid);
  if (!token || !locationId) return 0;
  const tz = (r.timeZone as string) ?? "Australia/Melbourne";
  const start = (r.tradingDayStartMinutes as number) ?? 240;
  const today = tradingDateAt(new Date(), tz, start);
  let synced = 0;
  for (let back = 0; back < days; back++) {
    const date = addDays(today, -back);
    const { start: startAt, end: endAt } = tradingDayBounds(date, tz, start);
    const orders: SquareOrder[] = [];
    let cursor: string | undefined;
    do {
      const json = await squareFetch(token, "/v2/orders/search", {
        location_ids: [locationId], limit: 500, cursor,
        query: { filter: { date_time_filter: { closed_at: { start_at: startAt, end_at: endAt } }, state_filter: { states: ["COMPLETED"] } },
          sort: { sort_field: "CLOSED_AT", sort_order: "ASC" } },
      });
      orders.push(...(json.orders ?? []));
      cursor = json.cursor;
    } while (cursor);
    const agg = aggregateOrders(orders, locationId);
    const ref = db.doc(`restaurants/${rid}`);
    const old = await ref.collection("squareSales").where("tradingDate", "==", date).get();
    const batch = db.batch();
    old.docs.forEach((d) => batch.delete(d.ref));
    batch.set(ref.collection("sales").doc(date), { tradingDate: date, netSalesExGst: agg.netSalesExGst, orderCount: agg.orderCount,
      source: "square", syncedAt: FieldValue.serverTimestamp() });
    for (const it of agg.items) {
      const safeId = it.id.replace(/[/]/g, "_").slice(0, 300);
      batch.set(ref.collection("squareSales").doc(`${date}_${safeId}`), { tradingDate: date, menuItemId: safeId, name: it.name, qty: it.qty, isModifier: it.isModifier });
      batch.set(ref.collection("squareMenu").doc(safeId), { name: it.name, isModifier: it.isModifier, lastSoldDate: date }, { merge: true });
    }
    await batch.commit();
    synced++;
  }
  await db.doc(`restaurants/${rid}`).set({ squareLastSyncAt: FieldValue.serverTimestamp() }, { merge: true });
  return synced;
}

export const squareSyncNow = onCall({ secrets: [SQUARE_CLIENT_SECRET], timeoutSeconds: 300 }, async (req) => {
  const rid = await requireOwner(req);
  const days = await syncRestaurant(rid, 7);
  if (!days) throw new HttpsError("failed-precondition", "Connect Square and choose the location first.");
  return { days };
});

/** Every morning at 4:30 (after the trading day changes), sync the last 3 days. */
export const squareDailySync = onSchedule({ schedule: "30 4 * * *", timeZone: "Australia/Melbourne", secrets: [SQUARE_CLIENT_SECRET], timeoutSeconds: 540 },
  async () => {
    const restaurants = await getFirestore().collection("restaurants").where("squareLocationId", "!=", null).get();
    for (const r of restaurants.docs) {
      try { await syncRestaurant(r.id, 3); } catch (e) { logger.error("Square sync failed", { rid: r.id, error: String(e) }); }
    }
  });

/** 1:00 am: tell Owners if a section's closing count wasn't finished (spec §9). Skips days with no counts (closed). */
export const missingCloseReminder = onSchedule({ schedule: "0 1 * * *", timeZone: "Australia/Melbourne" }, async () => {
  const db = getFirestore();
  const restaurants = await db.collection("restaurants").get();
  for (const r of restaurants.docs) {
    const d = r.data();
    const date = tradingDateAt(new Date(), d.timeZone ?? "Australia/Melbourne", d.tradingDayStartMinutes ?? 240);
    const anyCounts = await r.ref.collection("counts").where("tradingDate", "==", date).limit(1).get();
    if (anyCounts.empty) continue;   // closed today
    const items = await r.ref.collection("items").get();
    const sections = [...new Set(items.docs.filter((i) => !i.data().deletedAt && i.data().countStock !== false).map((i) => i.data().section as string))];
    const sessions = await r.ref.collection("countSessions").where("tradingDate", "==", date).where("kind", "==", "closing").get();
    const missing = missingClosing(sections, sessions.docs.map((s) => s.data().section as string));
    if (!missing.length) continue;
    await notify(r.id, "missingClose", { ownersOnly: true }, {
      title: "Closing count missing",
      body: `Closing count is missing for ${missing.map((s) => s.toUpperCase()).join(" and ")} · ${shortDate(date)}`,
      data: { tab: "count" },
    });
  }
});
