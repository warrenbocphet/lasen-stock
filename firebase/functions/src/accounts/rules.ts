// Guardrails and PIN helpers. Pure, unit-tested; mirrors the app's StaffGuard / PinRules.
import { scryptSync, randomBytes, timingSafeEqual } from "node:crypto";

export interface Member { id: string; role: string; status: string }

const activeOwners = (ms: Member[]) => ms.filter((m) => m.role === "owner" && m.status === "active");

export function removeBlocked(targetId: string, meId: string, members: Member[]): string | null {
  if (targetId === meId) return "You can't remove yourself.";
  const t = members.find((m) => m.id === targetId);
  if (!t) return "Not found.";
  if (t.role === "owner" && t.status === "active" && activeOwners(members).length <= 1) return "There must always be at least one Owner.";
  return null;
}

export function roleChangeBlocked(targetId: string, role: string, members: Member[]): string | null {
  if (!["staff", "owner"].includes(role)) return "Unknown role.";
  const t = members.find((m) => m.id === targetId);
  if (!t) return "Not found.";
  if (t.role === "owner" && role !== "owner" && t.status === "active" && activeOwners(members).length <= 1) {
    return "There must always be at least one Owner.";
  }
  return null;
}

export function deleteBlocked(meId: string, members: Member[]): string | null {
  const me = members.find((m) => m.id === meId);
  if (me?.role === "owner" && me.status === "active" && activeOwners(members).length <= 1) {
    return "You are the only Owner. Make someone else an Owner first.";
  }
  return null;
}

export function pinProblem(pin: string): string | null {
  if (!/^[0-9]{4}$/.test(pin)) return "Use exactly 4 digits.";
  const d = [...pin].map(Number);
  if (new Set(d).size === 1) return "Too easy to guess.";
  const steps = d.slice(1).map((x, i) => x - d[i]);
  if (steps.every((s) => s === 1) || steps.every((s) => s === -1)) return "Too easy to guess.";
  return null;
}

/** "salt:hash" with scrypt. PINs and device secrets are never stored in plain text. */
export function hashSecret(secret: string, salt = randomBytes(16).toString("hex")): string {
  return `${salt}:${scryptSync(secret, salt, 32).toString("hex")}`;
}

export function verifySecret(secret: string, stored: string | undefined): boolean {
  if (!stored) return false;
  const [salt, hash] = stored.split(":");
  if (!salt || !hash) return false;
  const a = Buffer.from(hash, "hex"), b = scryptSync(secret, salt, 32);
  return a.length === b.length && timingSafeEqual(a, b);
}

/** After 5 wrong PINs on a device, wait a minute (then the count resets). */
export function pinLockedUntil(failures: number, lastFailure: number, now: number): number | null {
  if (failures < 5) return null;
  const until = lastFailure + 60_000;
  return until > now ? until : null;
}
