import { test } from "node:test";
import assert from "node:assert/strict";
import {
  normaliseRawText, matchSupplier, convertQty, exGst, priceChangePct, findDuplicate, processLines,
  type ReadLine, type ItemInfo, type ReadInvoice,
} from "./postprocess";

const chips: ItemInfo = { id: "i_chips", name: "Chips", unit: "kg", packs: [{ name: "carton", size: 10 }] };
const chilli: ItemInfo = { id: "i_chilli", name: "Long red chilli", unit: "kg", packs: [{ name: "box", size: 5 }] };
const pepsi: ItemInfo = { id: "i_pepsi", name: "Pepsi", unit: "can", packs: [{ name: "tray", size: 24 }] };

function line(p: Partial<ReadLine>): ReadLine {
  return {
    raw_text: "X", line_type: "product", matched_item_id: null, qty_on_invoice: null, pack_name: null,
    qty_in_item_unit: null, price_per_item_unit: null, line_total: null, confidence: "high", check_note: null, page: 1, ...p,
  };
}

test("normalised text drops quantities, prices and punctuation (same vectors as the app)", () => {
  assert.equal(normaliseRawText("CHIPS 3/8 CUT 2X10KG CTN ... 1 $42.00"), "chips cut 2x10kg ctn");
  assert.equal(normaliseRawText("BEEF BRISKET 2 x 10KG CTN"), "beef brisket 10kg ctn");
  assert.equal(normaliseRawText("  Ớt   đỏ  1kg "), "ớt đỏ 1kg");
  assert.equal(normaliseRawText("12 34.50"), "");
});

test("supplier match by name", () => {
  const s = [{ id: "a", name: "Fresh Veg Co" }, { id: "b", name: "Harbour Drinks" }];
  assert.equal(matchSupplier("FRESH VEG CO.", s), "a");
  assert.equal(matchSupplier("Harbour Drinks Pty Ltd", s), "b");
  assert.equal(matchSupplier("Unknown Traders", s), null);
  assert.equal(matchSupplier(null, s), null);
});

test("pack conversion uses the item's own pack sizes", () => {
  assert.deepEqual(convertQty(line({ qty_on_invoice: 2, pack_name: "CARTONS", qty_in_item_unit: 99 }), chips), { qty: 20, pack: "carton" });
  assert.deepEqual(convertQty(line({ qty_on_invoice: 3, pack_name: "kg" }), chips), { qty: 3, pack: null });
  // Unknown pack: trust Claude's conversion.
  assert.deepEqual(convertQty(line({ qty_on_invoice: 1, pack_name: "bag", qty_in_item_unit: 12.5 }), chips), { qty: 12.5, pack: "bag" });
  assert.deepEqual(convertQty(line({ qty_on_invoice: 2, pack_name: "tray" }), pepsi), { qty: 48, pack: "tray" });
  assert.deepEqual(convertQty(line({ qty_in_item_unit: null }), undefined), { qty: null, pack: null });
});

test("GST and price change", () => {
  assert.equal(exGst(11, true), 10);
  assert.equal(exGst(11, false), 11);
  assert.equal(priceChangePct(9, 8.2), 9.8);
  assert.equal(priceChangePct(9, null), null);
  assert.equal(priceChangePct(9, 0), null);
});

test("duplicates: same number, or same date and total; ignores failed and undone", () => {
  const existing = [
    { id: "old1", supplierId: "s", invoiceNumber: "HD-8812", invoiceDate: "2026-12-07", total: 96.2, status: "confirmed" },
    { id: "old2", supplierId: "s", invoiceNumber: null, invoiceDate: "2026-12-05", total: 50, status: "ready" },
    { id: "old3", supplierId: "s", invoiceNumber: "ZZ-1", invoiceDate: null, total: null, status: "undone" },
  ];
  assert.equal(findDuplicate({ id: "new", supplierId: "s", invoiceNumber: "hd-8812 ", invoiceDate: null, total: null }, existing), "old1");
  assert.equal(findDuplicate({ id: "new", supplierId: "s", invoiceNumber: null, invoiceDate: "2026-12-05", total: 50.001 }, existing), "old2");
  assert.equal(findDuplicate({ id: "new", supplierId: "s", invoiceNumber: "ZZ-1", invoiceDate: null, total: null }, existing), null);
  assert.equal(findDuplicate({ id: "new", supplierId: "other", invoiceNumber: "HD-8812", invoiceDate: null, total: null }, existing), null);
  assert.equal(findDuplicate({ id: "old1", supplierId: "s", invoiceNumber: "HD-8812", invoiceDate: null, total: null }, existing), null);
});

const read: ReadInvoice = {
  supplier_name: "Fresh Veg Co", invoice_number: "FV-20419", invoice_date: "2026-12-08", total: 104.5, prices_incl_gst: false,
  lines: [
    line({ raw_text: "CHIPS 3/8 CUT 2X10KG CTN", matched_item_id: "i_chips", qty_on_invoice: 2, pack_name: "carton", line_total: 84 }),
    line({ raw_text: "LONG RED CHILLI", matched_item_id: null, qty_on_invoice: 1, pack_name: "box", price_per_item_unit: 9 }),
    line({ raw_text: "MYSTERY HERB", matched_item_id: "i_made_up", qty_on_invoice: 1, confidence: "low" }),
    line({ raw_text: "FREIGHT", line_type: "freight", line_total: 5 }),
  ],
};

test("lines: matches, remembered matches, made-up ids, notes without prices", () => {
  const { lines, prices } = processLines(read, {
    items: [chips, chilli], priceAlertPct: 5, currentPrices: { i_chips: 4.2, i_chilli: 8.2 },
    memory: [{ rawNorm: "long red chilli", itemId: "i_chilli", packName: "box" }],
  });
  assert.equal(lines.length, 4);
  assert.deepEqual([lines[0].matchedItemId, lines[0].qtyInItemUnit, lines[0].resolution], ["i_chips", 20, "matched"]);
  // Remembered from an earlier invoice of this supplier.
  assert.deepEqual([lines[1].matchedItemId, lines[1].qtyInItemUnit, lines[1].fromMemory], ["i_chilli", 5, true]);
  // An id not in the item list is dropped.
  assert.equal(lines[2].matchedItemId, null);
  assert.equal(lines[2].resolution, "pending");
  assert.equal(lines[2].checkNote, "New item?");
  assert.deepEqual([lines[3].resolution, lines[3].matchedItemId, lines[3].qtyInItemUnit], ["none", null, null]);
  for (const l of lines) assert.ok(!(l.checkNote ?? "").includes("$") && !(l.checkNote ?? "").toLowerCase().includes("price"));

  // Prices (owner only): chips 84 / 20 kg = 4.2 → unchanged; chilli $9 vs $8.20 → +9.8%, flagged above 5%.
  assert.equal(prices.length, 3);
  assert.deepEqual([prices[0].unitPrice, prices[0].changePct, prices[0].flagged], [4.2, 0, false]);
  assert.deepEqual([prices[1].unitPrice, prices[1].changePct, prices[1].flagged], [9, 9.8, true]);
  assert.equal(prices[2].itemId, null);
});

test("prices including GST are divided and noted", () => {
  const { prices } = processLines({ ...read, prices_incl_gst: true, lines: [read.lines[0]] }, {
    items: [chips], memory: [], currentPrices: {}, priceAlertPct: 5,
  });
  assert.equal(prices[0].unitPrice, 3.8182);
  assert.equal(prices[0].note, "Price shown incl. GST, divided by 1.1");
});

test("matched line with no quantity asks to check", () => {
  const { lines } = processLines({ ...read, lines: [line({ raw_text: "CHIPS", matched_item_id: "i_chips" })] }, {
    items: [chips], memory: [], currentPrices: {}, priceAlertPct: 5,
  });
  assert.equal(lines[0].checkNote, "Quantity unclear");
});
