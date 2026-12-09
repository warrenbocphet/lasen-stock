import { test } from "node:test";
import assert from "node:assert/strict";
import { recipients } from "./push";
import { buildPrompt, fakeRead, InvoiceSchema } from "./invoice/reader";

type M = { id: string; role: string; status: string; notificationPrefs?: Record<string, boolean> };
const members: M[] = [
  { id: "mai", role: "owner", status: "active" },
  { id: "linh", role: "staff", status: "active", notificationPrefs: { invoiceReady: false } },
  { id: "minh", role: "staff", status: "active" },
  { id: "hung", role: "staff", status: "removed" },
  { id: "an", role: "owner", status: "active", notificationPrefs: { prepIssue: false } },
];

test("push recipients respect role, status and each person's setting", () => {
  assert.deepEqual(recipients(members, "prepIssue", { ownersOnly: true }), ["mai"]);
  assert.deepEqual(recipients(members, "invoiceReady", { uids: ["linh", "minh"] }), ["minh"]);
  assert.deepEqual(recipients(members, "orderCutoff", {}), ["mai", "linh", "minh", "an"]);
  assert.deepEqual(recipients(members, "invoiceReady", { uids: ["hung"] }), []);
});

test("prompt lists items with packs and never asks for prices in staff notes", () => {
  const p = buildPrompt([{ id: "i_chips", name: "Chips", unit: "kg", packs: [{ name: "carton", size: 10 }] }], ["Fresh Veg Co"]);
  assert.ok(p.includes("i_chips|Chips|kg|carton=10kg"));
  assert.ok(p.includes("Known suppliers: Fresh Veg Co."));
  assert.ok(p.includes("never mention prices"));
});

test("the emulator's fake reading matches the schema Claude must follow", () => {
  const fake = fakeRead([{ id: "i_chilli", name: "Long red chilli", unit: "kg", packs: [] }]);
  assert.equal(InvoiceSchema.safeParse(fake).success, true);
  assert.equal(fake.lines[0].matched_item_id, "i_chilli");
  assert.equal(fake.lines[1].matched_item_id, null);   // onion not in the list given
});
