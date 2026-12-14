import { test } from "node:test";
import assert from "node:assert/strict";
import { passwordEmail, allowSend } from "./compose";

const link = "https://lasen-superapp.firebaseapp.com/__/auth/action?mode=resetPassword&oobCode=abc&apiKey=k&lang=en";

test("invite email: restaurant name, first name, link in text and button", () => {
  const m = passwordEmail({ kind: "invite", name: "Linh  Tran", restaurant: "LASEN", link });
  assert.equal(m.subject, "You're invited to LASEN Stock Control");
  assert.match(m.text, /^Hi Linh,/);
  assert.ok(m.text.includes(`Set your password: ${link}`));
  assert.ok(m.html.includes("LASEN Stock Control"));
  assert.ok(m.html.includes(link.replace(/&/g, "&amp;")));
  assert.doesNotMatch(m.text, /ignore this email/);
});

test("reset email says it can be ignored; names are escaped in HTML", () => {
  const m = passwordEmail({ kind: "reset", name: "<b>Mai</b>", restaurant: "Phở & Co's", link });
  assert.equal(m.subject, "Reset your Phở & Co's Stock Control password");
  assert.ok(m.html.includes("Phở &amp; Co&#39;s Stock Control"));
  assert.match(m.text, /ignore this email/);
  assert.ok(!m.html.includes("<b>Mai</b>"));
  assert.ok(m.html.includes("&lt;b&gt;Mai&lt;/b&gt;"));
});

test("no name falls back to 'there'", () => {
  assert.match(passwordEmail({ kind: "reset", restaurant: "LASEN", link }).text, /^Hi there,/);
});

test("at most one email a minute and five a day per person", () => {
  const t0 = 1_000_000_000;
  let h: number[] = [];
  let r = allowSend(h, t0); assert.equal(r.ok, true); h = r.history;
  assert.equal(allowSend(h, t0 + 30_000).ok, false);            // within a minute
  for (let i = 1; i <= 4; i++) { r = allowSend(h, t0 + i * 120_000); assert.equal(r.ok, true); h = r.history; }
  assert.equal(allowSend(h, t0 + 3_600_000).ok, false);         // 6th in a day
  r = allowSend(h, t0 + 86_400_000 + 1);                         // a day later the oldest drops off
  assert.equal(r.ok, true);
  assert.equal(r.history.length, 5);
});
