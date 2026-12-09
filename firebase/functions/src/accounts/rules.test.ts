import { test } from "node:test";
import assert from "node:assert/strict";
import { removeBlocked, roleChangeBlocked, deleteBlocked, pinProblem, hashSecret, verifySecret, pinLockedUntil } from "./rules";

const team = [
  { id: "mai", role: "owner", status: "active" }, { id: "linh", role: "staff", status: "active" },
  { id: "an", role: "owner", status: "invited" },
];

test("guardrails match the app", () => {
  assert.ok(removeBlocked("mai", "mai", team));
  assert.ok(removeBlocked("mai", "linh", team));                       // last active owner
  assert.equal(removeBlocked("linh", "mai", team), null);
  assert.ok(roleChangeBlocked("mai", "staff", team));
  assert.equal(roleChangeBlocked("linh", "owner", team), null);
  assert.ok(roleChangeBlocked("linh", "manager", team));               // unknown role refused
  assert.ok(deleteBlocked("mai", team));
  assert.equal(deleteBlocked("linh", team), null);
  const two = [...team, { id: "bao", role: "owner", status: "active" }];
  assert.equal(removeBlocked("mai", "bao", two), null);
  assert.equal(deleteBlocked("mai", two), null);
});

test("PIN rules", () => {
  assert.equal(pinProblem("2580"), null);
  assert.ok(pinProblem("1234"));
  assert.ok(pinProblem("4444"));
  assert.ok(pinProblem("123"));
  assert.ok(pinProblem("12ab"));
});

test("PINs are hashed with salt and verified", () => {
  const h = hashSecret("2580");
  assert.ok(!h.includes("2580"));
  assert.notEqual(hashSecret("2580"), h);       // different salt each time
  assert.ok(verifySecret("2580", h));
  assert.ok(!verifySecret("2581", h));
  assert.ok(!verifySecret("2580", undefined));
  assert.ok(!verifySecret("2580", "garbage"));
});

test("PIN attempts are rate limited", () => {
  assert.equal(pinLockedUntil(4, 0, 1000), null);
  assert.equal(pinLockedUntil(5, 1000, 2000), 61000);
  assert.equal(pinLockedUntil(5, 1000, 62000), null);
});
