// Staff accounts, PINs, shared devices and account deletion (spec §10.10–§10.12).
// Every guardrail is enforced here, not only in the app.
import { getFirestore, FieldValue } from "firebase-admin/firestore";
import { getAuth } from "firebase-admin/auth";
import { onCall, HttpsError, type CallableRequest } from "firebase-functions/v2/https";
import { randomBytes } from "node:crypto";
import { sendPasswordEmail, GMAIL_APP_PASSWORD } from "../mail/send";
import { removeBlocked, roleChangeBlocked, deleteBlocked, pinProblem, hashSecret, verifySecret, pinLockedUntil, type Member } from "./rules";

const db = () => getFirestore();

async function caller(req: CallableRequest): Promise<{ uid: string; rid: string; role: string }> {
  const uid = req.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Sign in first.");
  const rid = (await db().doc(`userIndex/${uid}`).get()).data()?.restaurantId as string | undefined;
  if (!rid) throw new HttpsError("permission-denied", "No restaurant.");
  const m = (await db().doc(`restaurants/${rid}/members/${uid}`).get()).data();
  if (m?.status !== "active") throw new HttpsError("permission-denied", "This account can't open the app any more.");
  return { uid, rid, role: m.role };
}

async function owner(req: CallableRequest) {
  const c = await caller(req);
  if (c.role !== "owner") throw new HttpsError("permission-denied", "Owner only.");
  return c;
}

async function members(rid: string): Promise<Member[]> {
  const snap = await db().collection(`restaurants/${rid}/members`).get();
  return snap.docs.map((d) => ({ id: d.id, role: d.data().role, status: d.data().status }));
}

const fail = (reason: string | null) => { if (reason) throw new HttpsError("failed-precondition", reason); };

/** Adds a person and emails them a "Set your password" link from the restaurant's Gmail. */
export const inviteStaff = onCall({ secrets: [GMAIL_APP_PASSWORD] }, async (req) => {
  const { rid, uid: by } = await owner(req);
  const { name, email, role } = req.data as { name?: string; email?: string; role?: string };
  const cleanName = (name ?? "").trim().replace(/\s+/g, " ");
  const cleanEmail = (email ?? "").trim().toLowerCase();
  if (!cleanName || !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(cleanEmail)) throw new HttpsError("invalid-argument", "Type a name and a valid email.");
  if (!["staff", "owner"].includes(role ?? "")) throw new HttpsError("invalid-argument", "Choose Staff or Owner.");
  const auth = getAuth();
  let user = await auth.getUserByEmail(cleanEmail).catch(() => null);
  if (user) {
    const other = (await db().doc(`userIndex/${user.uid}`).get()).data()?.restaurantId;
    if (other && other !== rid) throw new HttpsError("already-exists", "This email is already used by another restaurant.");
    const existing = (await db().doc(`restaurants/${rid}/members/${user.uid}`).get()).data();
    if (existing && existing.status !== "removed") throw new HttpsError("already-exists", "This person already has access.");
  } else {
    user = await auth.createUser({ email: cleanEmail, displayName: cleanName, password: randomBytes(24).toString("base64url") });
  }
  await auth.updateUser(user.uid, { disabled: false, displayName: cleanName });
  const batch = db().batch();
  batch.set(db().doc(`restaurants/${rid}/members/${user.uid}`), {
    name: cleanName, email: cleanEmail, role, status: "invited", invitedBy: by, invitedAt: FieldValue.serverTimestamp(),
    notificationPrefs: { invoiceReady: true, orderCutoff: true, prepIssue: role === "owner", missingClose: role === "owner" },
  }, { merge: true });
  batch.set(db().doc(`userIndex/${user.uid}`), { restaurantId: rid });
  await batch.commit();
  const emailSent = await sendPasswordEmail({ uid: user.uid, email: cleanEmail, name: cleanName, rid, kind: "invite" });
  return { uid: user.uid, email: cleanEmail, emailSent };
});

/**
 * "Forgot password?" on the sign-in screen, and the Owner's "Resend invite" / "Send password reset".
 * Works signed out. Always answers the same way, so it never reveals whether an email has an account.
 * Invited people get the invite wording; removed or disabled accounts get nothing. Max 1 a minute, 5 a day per person.
 */
export const requestPasswordEmail = onCall({ secrets: [GMAIL_APP_PASSWORD] }, async (req) => {
  const email = String((req.data as { email?: string })?.email ?? "").trim().toLowerCase();
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) throw new HttpsError("invalid-argument", "Type a valid email.");
  const user = await getAuth().getUserByEmail(email).catch(() => null);
  if (user && !user.disabled) {
    const rid = (await db().doc(`userIndex/${user.uid}`).get()).data()?.restaurantId as string | undefined;
    const m = rid ? (await db().doc(`restaurants/${rid}/members/${user.uid}`).get()).data() : undefined;
    if (rid && m && m.status !== "removed") {
      await sendPasswordEmail({ uid: user.uid, email, name: m.name, rid, kind: m.status === "invited" ? "invite" : "reset" });
    }
  }
  return { ok: true };
});

export const setRole = onCall(async (req) => {
  const { rid } = await owner(req);
  const { uid, role } = req.data as { uid: string; role: string };
  fail(roleChangeBlocked(uid, role, await members(rid)));
  await db().doc(`restaurants/${rid}/members/${uid}`).update({ role, updatedAt: FieldValue.serverTimestamp() });
  return { ok: true };
});

/** Signs them out everywhere straight away; their past counts and prep ticks stay. */
export const removeAccess = onCall(async (req) => {
  const { rid, uid: me } = await owner(req);
  const { uid } = req.data as { uid: string };
  fail(removeBlocked(uid, me, await members(rid)));
  await db().doc(`restaurants/${rid}/members/${uid}`).update({ status: "removed", removedBy: me, removedAt: FieldValue.serverTimestamp() });
  await getAuth().updateUser(uid, { disabled: true }).catch(() => undefined);
  await getAuth().revokeRefreshTokens(uid).catch(() => undefined);
  return { ok: true };
});

export const restoreAccess = onCall(async (req) => {
  const { rid } = await owner(req);
  const { uid } = req.data as { uid: string };
  const ref = db().doc(`restaurants/${rid}/members/${uid}`);
  const m = (await ref.get()).data();
  if (!m || m.deletedAt) throw new HttpsError("failed-precondition", "This account was deleted. Add them again.");
  await ref.update({ status: m.activatedAt ? "active" : "invited", removedAt: FieldValue.delete() });
  await getAuth().updateUser(uid, { disabled: false });
  return { ok: true };
});

/** Apple 5.1.1(v): anyone can delete their account. Records stay, shown as "Former staff". */
export const deleteMyAccount = onCall(async (req) => {
  const { uid, rid } = await caller(req);
  fail(deleteBlocked(uid, await members(rid)));
  const batch = db().batch();
  batch.set(db().doc(`restaurants/${rid}/members/${uid}`), {
    name: "Former staff", email: FieldValue.delete(), status: "removed", deletedAt: FieldValue.serverTimestamp(),
    notificationPrefs: FieldValue.delete(), fcmTokens: FieldValue.delete(), pinSet: false,
  }, { merge: true });
  batch.delete(db().doc(`userIndex/${uid}`));
  batch.set(db().doc(`serverSecrets/${rid}`), { pins: { [uid]: FieldValue.delete() } }, { merge: true });
  await batch.commit();
  await getAuth().deleteUser(uid);
  return { deletedAt: new Date().toISOString() };
});

/** My PIN for shared devices. Each PIN must be unique in the restaurant. */
export const setMyPin = onCall(async (req) => {
  const { uid, rid } = await caller(req);
  const { pin } = req.data as { pin?: string };
  fail(pinProblem(pin ?? ""));
  const secrets = (await db().doc(`serverSecrets/${rid}`).get()).data() ?? {};
  const pins = (secrets.pins ?? {}) as Record<string, string>;
  for (const [other, hash] of Object.entries(pins)) {
    if (other !== uid && verifySecret(pin!, hash)) throw new HttpsError("already-exists", "Choose a different PIN.");
  }
  await db().doc(`serverSecrets/${rid}`).set({ pins: { [uid]: hashSecret(pin!) } }, { merge: true });
  await db().doc(`restaurants/${rid}/members/${uid}`).set({ pinSet: true }, { merge: true });
  return { ok: true };
});

/** Owner turns on shared mode on this phone/iPad. Returns the device's id and secret (kept in its Keychain). */
export const enableSharedDevice = onCall(async (req) => {
  const { rid, uid } = await owner(req);
  const { name } = req.data as { name?: string };
  const deviceId = randomBytes(12).toString("hex");
  const secret = randomBytes(32).toString("base64url");
  await db().doc(`serverSecrets/${rid}`).set({ devices: { [deviceId]: {
    secretHash: hashSecret(secret), name: name || "Kitchen phone", createdBy: uid, createdAt: new Date().toISOString(), failures: 0, lastFailure: 0,
  } } }, { merge: true });
  return { restaurantId: rid, deviceId, deviceSecret: secret };
});

export const disableSharedDevice = onCall(async (req) => {
  const { rid } = await owner(req);
  const { deviceId } = req.data as { deviceId?: string };
  if (deviceId) await db().doc(`serverSecrets/${rid}`).set({ devices: { [deviceId]: FieldValue.delete() } }, { merge: true });
  return { ok: true };
});

/**
 * PIN unlock on a shared device (no sign-in needed: the device proves itself with its secret).
 * Returns a sign-in token for the person whose PIN it is, so every change is recorded as them.
 */
export const unlockWithPin = onCall(async (req) => {
  const { restaurantId, deviceId, deviceSecret, pin } = req.data as Record<string, string | undefined>;
  if (!restaurantId || !deviceId || !deviceSecret || !pin) throw new HttpsError("invalid-argument", "Missing data.");
  const ref = db().doc(`serverSecrets/${restaurantId}`);
  const secrets = (await ref.get()).data() ?? {};
  const device = secrets.devices?.[deviceId];
  if (!device || !verifySecret(deviceSecret, device.secretHash)) {
    throw new HttpsError("permission-denied", "Shared mode was turned off for this device. Ask the Owner.");
  }
  const locked = pinLockedUntil(device.failures ?? 0, device.lastFailure ?? 0, Date.now());
  if (locked) throw new HttpsError("resource-exhausted", "Too many tries. Wait a minute.");
  const pins = (secrets.pins ?? {}) as Record<string, string>;
  const uid = Object.keys(pins).find((u) => verifySecret(pin, pins[u]));
  const m = uid ? (await db().doc(`restaurants/${restaurantId}/members/${uid}`).get()).data() : undefined;
  if (!uid || m?.status !== "active") {
    const failures = (device.failures ?? 0) >= 5 ? 1 : (device.failures ?? 0) + 1;
    await ref.set({ devices: { [deviceId]: { failures, lastFailure: Date.now() } } }, { merge: true });
    throw new HttpsError("not-found", "PIN not found. Try again.");
  }
  await ref.set({ devices: { [deviceId]: { failures: 0, lastFailure: 0 } } }, { merge: true });
  const token = await getAuth().createCustomToken(uid, { sharedDevice: true });
  return { token, name: m.name, role: m.role };
});
