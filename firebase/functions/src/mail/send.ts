// Sends account emails through the restaurant's Gmail (an App Password kept in Secret Manager).
import { getFirestore, FieldValue } from "firebase-admin/firestore";
import { getAuth } from "firebase-admin/auth";
import { defineSecret, defineString } from "firebase-functions/params";
import { logger } from "firebase-functions";
import { createTransport } from "nodemailer";
import { passwordEmail, allowSend, type PasswordEmailKind } from "./compose";

/** Set with `firebase functions:secrets:set GMAIL_APP_PASSWORD` (a Google "App password", not the Gmail password). */
export const GMAIL_APP_PASSWORD = defineSecret("GMAIL_APP_PASSWORD");
/** The Gmail account that sends the emails (the App Password belongs to it). */
export const MAIL_FROM = defineString("MAIL_FROM", { default: "lasen.kitchen.mel@gmail.com" });

const isEmulator = () => process.env.FUNCTIONS_EMULATOR === "true";

/**
 * Creates a fresh password link and emails it. Returns false if the per-person limit was hit or sending failed.
 * In the emulator nothing is sent: the email goes to the server-only `devOutbox` collection (used by tests).
 */
export async function sendPasswordEmail(p: { uid: string; email: string; name?: string; rid: string; kind: PasswordEmailKind }): Promise<boolean> {
  const db = getFirestore();
  const limitRef = db.doc(`serverState/mail_${p.uid}`);
  const allowed = await db.runTransaction(async (tx) => {
    const res = allowSend(((await tx.get(limitRef)).data()?.sent as number[] | undefined) ?? [], Date.now());
    tx.set(limitRef, { sent: res.history });
    return res.ok;
  });
  if (!allowed) {
    logger.warn("Password email limit reached", { uid: p.uid });
    return false;
  }
  const restaurant = ((await db.doc(`restaurants/${p.rid}`).get()).data()?.name as string | undefined) ?? "LASEN";
  const link = await getAuth().generatePasswordResetLink(p.email);
  const mail = passwordEmail({ kind: p.kind, name: p.name, restaurant, link });

  if (isEmulator()) {
    await db.collection("devOutbox").add({ to: p.email, kind: p.kind, ...mail, at: FieldValue.serverTimestamp() });
    logger.info("Emulator: email not sent", { to: p.email, subject: mail.subject, link });
    return true;
  }
  try {
    const from = MAIL_FROM.value();
    const transport = createTransport({ service: "gmail", auth: { user: from, pass: GMAIL_APP_PASSWORD.value() } });
    await transport.sendMail({ from: { name: `${restaurant} Stock Control`, address: from }, to: p.email, ...mail });
    return true;
  } catch (e) {
    logger.error("Sending email failed", { uid: p.uid, error: (e as Error).message });
    return false;
  }
}
