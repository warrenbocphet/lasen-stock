import { test } from "node:test";
import assert from "node:assert/strict";
import { tradingDateAt, tradingDayBounds, aggregateOrders, missingClosing, shortDate, addDays, type SquareOrder } from "./logic";

const MEL = "Australia/Melbourne";

test("trading day matches the app (4 am cut-off)", () => {
  // 12:20 am Tue 8 Dec Melbourne (AEDT, UTC+11) = 13:20 UTC Mon 7 Dec
  assert.equal(tradingDateAt(new Date("2026-12-07T13:20:00Z"), MEL, 240), "2026-12-07");
  assert.equal(tradingDateAt(new Date("2026-12-07T17:00:00Z"), MEL, 240), "2026-12-08"); // 4:00 am Tue
  assert.equal(tradingDateAt(new Date("2026-12-07T13:20:00Z"), MEL, 0), "2026-12-08");
});

test("trading day bounds in UTC, across daylight saving", () => {
  // Summer (UTC+11): Mon 7 Dec 4 am → Tue 8 Dec 4 am
  assert.deepEqual(tradingDayBounds("2026-12-07", MEL, 240), { start: "2026-12-06T17:00:00.000Z", end: "2026-12-07T17:00:00.000Z" });
  // Winter (UTC+10)
  assert.deepEqual(tradingDayBounds("2026-07-01", MEL, 240), { start: "2026-06-30T18:00:00.000Z", end: "2026-07-01T18:00:00.000Z" });
  // DST starts Sun 4 Oct 2026 (2 am → 3 am): that trading day is 23 hours long.
  const b = tradingDayBounds("2026-10-03", MEL, 240);
  assert.equal((Date.parse(b.end) - Date.parse(b.start)) / 3600000, 23);
});

test("date helpers", () => {
  assert.equal(addDays("2026-12-31", 1), "2027-01-01");
  assert.equal(shortDate("2026-12-07"), "Mon 7 Dec");
});

// Shapes from a real LA'SEN order (amounts in cents, GST inclusive), customer details removed.
const orders: SquareOrder[] = [
  { location_id: "L1", state: "COMPLETED",
    line_items: [{ catalog_object_id: "V_PORK", name: "Charcoal Grilled Pork Chop with Broken Rice", variation_name: "Regular", quantity: "1" }],
    net_amounts: { total_money: { amount: 1190 }, tax_money: { amount: 108 }, tip_money: { amount: 0 }, service_charge_money: { amount: 0 } } },
  { location_id: "L1", state: "COMPLETED",
    line_items: [{ catalog_object_id: "V_VERMI", name: "Roasted Chicken Vermi", variation_name: "Regular", quantity: "2",
      modifiers: [{ catalog_object_id: "M_EXTRA", name: "Extra Meat", quantity: "1" }] }],
    net_amounts: { total_money: { amount: 3780 }, tax_money: { amount: 344 }, tip_money: { amount: 200 } } },
  { location_id: "L1", state: "COMPLETED",
    line_items: [{ catalog_object_id: "V_VERMI", name: "Roasted Chicken Vermi", variation_name: "Large", quantity: "1" }],
    net_amounts: { total_money: { amount: 1890 }, tax_money: { amount: 172 } },
    return_amounts: { total_money: { amount: 1890 }, tax_money: { amount: 172 } } },
  { location_id: "OTHER_BUSINESS", state: "COMPLETED", line_items: [{ catalog_object_id: "X", name: "Fried chicken", quantity: "5" }],
    net_amounts: { total_money: { amount: 9999 }, tax_money: { amount: 0 } } },
  { location_id: "L1", state: "OPEN", line_items: [{ catalog_object_id: "V_PORK", quantity: "9" }], net_amounts: { total_money: { amount: 5000 } } },
];

test("Square orders: net sales ex GST, this location only, completed only", () => {
  const a = aggregateOrders(orders, "L1");
  // (1190−108) + (3780−344−200) + (1890−172) − (1890−172) = 1082 + 3236 = 4318 cents
  assert.equal(a.netSalesExGst, 43.18);
  assert.equal(a.orderCount, 3);
});

test("Square orders: quantities per menu item and modifier", () => {
  const a = aggregateOrders(orders, "L1");
  const byId = Object.fromEntries(a.items.map((i) => [i.id, i]));
  assert.equal(byId.V_PORK.qty, 1);
  assert.equal(byId.V_VERMI.qty, 3);                  // same variation id across orders
  assert.equal(byId.M_EXTRA.qty, 2);                  // modifier × line quantity
  assert.equal(byId.M_EXTRA.isModifier, true);
  assert.equal(byId.X, undefined);                    // other business ignored
});

test("missing closing sections", () => {
  assert.deepEqual(missingClosing(["foh", "boh"], ["foh"]), ["boh"]);
  assert.deepEqual(missingClosing(["boh"], ["boh"]), []);
});
