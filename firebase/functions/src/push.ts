// Push notifications (spec §9) via Firebase Cloud Messaging → APNs.
import { getFirestore } from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";
import { logger } from "firebase-functions";

export type NotificationPref = "invoiceReady" | "orderCutoff" | "prepIssue" | "missingClose";

/** Who should get a notification: active members who haven't turned that kind off. Pure, unit-tested. */
export function recipients(
  members: { id: string; role: string; status: string; notificationPrefs?: Record<string, boolean> }[],
  pref: NotificationPref,
  only: { uids?: string[]; ownersOnly?: boolean },
): string[] {
  return members
    .filter((m) => m.status === "active")
    .filter((m) => !only.ownersOnly || m.role === "owner")
    .filter((m) => !only.uids || only.uids.includes(m.id))
    .filter((m) => m.notificationPrefs?.[pref] !== false)
    .map((m) => m.id);
}

export async function notify(rid: string, pref: NotificationPref, only: { uids?: string[]; ownersOnly?: boolean },
  message: { title: string; body: string; data: Record<string, string> }): Promise<void> {
  const db = getFirestore();
  const snap = await db.collection(`restaurants/${rid}/members`).get();
  const members = snap.docs.map((d) => ({ id: d.id, ...(d.data() as any) }));
  const uids = recipients(members, pref, only);
  const tokens = members.filter((m) => uids.includes(m.id)).flatMap((m) => (m.fcmTokens as string[] | undefined) ?? []);
  if (!tokens.length) {
    logger.info(`No devices to notify for ${pref}`, { rid, uids });
    return;
  }
  if (process.env.FUNCTIONS_EMULATOR === "true") {
    logger.info("Emulator: would send push", { tokens: tokens.length, ...message });
    return;
  }
  const res = await getMessaging().sendEachForMulticast({
    tokens,
    notification: { title: message.title, body: message.body },
    data: message.data,
    apns: { payload: { aps: { sound: "default" } } },
  });
  logger.info(`Push ${pref}: ${res.successCount} sent, ${res.failureCount} failed`, { rid });
}
