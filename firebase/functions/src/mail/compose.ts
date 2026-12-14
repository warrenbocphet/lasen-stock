// Account emails sent by the server from the restaurant's Gmail (pure parts, unit-tested).
// Firebase's own emails came from a shared firebaseapp.com sender and landed in spam.

export type PasswordEmailKind = "invite" | "reset";

export interface PasswordEmail {
  subject: string;
  text: string;
  html: string;
}

const esc = (s: string) =>
  s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;").replace(/'/g, "&#39;");

/** "Set your password" for a new person, or "Reset your password" for someone who forgot it. */
export function passwordEmail(p: { kind: PasswordEmailKind; name?: string; restaurant: string; link: string }): PasswordEmail {
  const name = (p.name ?? "").trim().split(/\s+/)[0] || "there";
  const restaurant = p.restaurant.trim() || "LASEN";
  const invite = p.kind === "invite";
  const subject = invite ? `You're invited to ${restaurant} Stock Control` : `Reset your ${restaurant} Stock Control password`;
  const intro = invite
    ? `You've been added to ${restaurant} Stock Control, the app the kitchen uses for stock counts, orders and prep.`
    : `Someone (hopefully you) asked to reset your ${restaurant} Stock Control password.`;
  const button = invite ? "Set your password" : "Choose a new password";
  const steps = [
    "Open this email on your iPhone with the Stock Control app installed.",
    `Tap "${button}". The app opens; choose a password (at least 8 characters).`,
    "The link works for 1 hour. If it has expired, tap \"Forgot password?\" in the app.",
  ];
  const outro = invite ? "" : "If you didn't ask for this, ignore this email. Your password stays the same.";

  const text = [
    `Hi ${name},`,
    "",
    intro,
    "",
    `${button}: ${p.link}`,
    "",
    ...steps.map((s, i) => `${i + 1}. ${s}`),
    ...(outro ? ["", outro] : []),
    "",
    restaurant,
  ].join("\n");

  const html = `<!doctype html><html><body style="margin:0;padding:24px;background:#f5f5f7;font-family:-apple-system,system-ui,sans-serif;color:#1c1c1e">
<div style="max-width:480px;margin:0 auto;background:#fff;border-radius:16px;padding:24px">
<p style="color:#004AAD;font-weight:700;margin:0 0 16px">${esc(restaurant)} Stock Control</p>
<p>Hi ${esc(name)},</p>
<p>${esc(intro)}</p>
<p style="margin:24px 0"><a href="${esc(p.link)}" style="background:#004AAD;color:#fff;text-decoration:none;font-weight:600;padding:12px 20px;border-radius:10px;display:inline-block">${esc(button)}</a></p>
<ol style="color:#6b6b70;padding-left:20px">${steps.map((s) => `<li>${esc(s)}</li>`).join("")}</ol>
${outro ? `<p style="color:#6b6b70">${esc(outro)}</p>` : ""}
<p style="color:#6b6b70;font-size:13px;word-break:break-all">If the button doesn't work, copy this link: ${esc(p.link)}</p>
</div></body></html>`;

  return { subject, text, html };
}

/** Sends allowed for one person: at most one a minute and 5 a day. Returns the kept history (ms timestamps). */
export function allowSend(history: number[], now: number): { ok: boolean; history: number[] } {
  const day = history.filter((t) => now - t < 86_400_000);
  if (day.some((t) => now - t < 60_000) || day.length >= 5) return { ok: false, history: day };
  return { ok: true, history: [...day, now] };
}
