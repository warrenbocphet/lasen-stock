// Deterministic invoice post-processing (spec §8 step 5). No AI, no Firebase: unit-tested.
// Claude reads the page; these rules decide quantities, prices, matches and duplicates.

export type LineType = "product" | "freight" | "tax" | "discount" | "other";
export type Resolution = "matched" | "pending" | "none";

/** One line as Claude returns it (see schema.ts). */
export interface ReadLine {
  raw_text: string;
  line_type: LineType;
  matched_item_id: string | null;
  qty_on_invoice: number | null;
  pack_name: string | null;
  qty_in_item_unit: number | null;
  price_per_item_unit: number | null;
  line_total: number | null;
  confidence: "high" | "medium" | "low";
  check_note: string | null;
  page: number | null;
}

export interface ReadInvoice {
  supplier_name: string | null;
  invoice_number: string | null;
  invoice_date: string | null;
  total: number | null;
  prices_incl_gst: boolean;
  lines: ReadLine[];
}

export interface ItemInfo {
  id: string;
  name: string;
  unit: string;
  packs: { name: string; size: number }[];
}

export interface MatchMemory {
  rawNorm: string;
  itemId: string;
  packName: string | null;
}

export interface ProcessedLine {
  index: number;
  rawText: string;
  lineType: LineType;
  matchedItemId: string | null;
  resolution: Resolution;
  qtyOnInvoice: number | null;
  packName: string | null;
  qtyInItemUnit: number | null;
  /** Shown to everyone: never mentions prices. */
  checkNote: string | null;
  page: number | null;
  fromMemory: boolean;
}

/** Owner-only price information for a line. */
export interface ProcessedPrice {
  index: number;
  itemId: string | null;
  /** AUD ex GST per item unit. */
  unitPrice: number | null;
  currentPrice: number | null;
  changePct: number | null;
  flagged: boolean;
  note: string | null;
}

export interface ExistingInvoice {
  id: string;
  supplierId: string | null;
  invoiceNumber: string | null;
  invoiceDate: string | null;
  total: number | null;
  status: string;
}

const round = (n: number, places = 4) => Math.round(n * 10 ** places) / 10 ** places;

/**
 * Text used to remember how a supplier's line maps to an item. Must match the app's
 * `InvoiceText.normalise` exactly: lowercase, letters/digits only, drop pure numbers and
 * single characters (quantities, prices, "x").
 */
export function normaliseRawText(s: string): string {
  return s
    .toLowerCase()
    .replace(/[^\p{L}\p{N}]+/gu, " ")
    .split(" ")
    .filter((t) => t.length > 1 && !/^\p{N}+$/u.test(t))
    .join(" ");
}

function simple(s: string): string {
  return normaliseRawText(s).replace(/s\b/g, "");
}

/** Finds the supplier by name: exact (ignoring case and punctuation), or one name contains the other. */
export function matchSupplier(name: string | null, suppliers: { id: string; name: string }[]): string | null {
  if (!name) return null;
  const n = normaliseRawText(name);
  if (!n) return null;
  const exact = suppliers.find((s) => normaliseRawText(s.name) === n);
  if (exact) return exact.id;
  const partial = suppliers.find((s) => {
    const sn = normaliseRawText(s.name);
    return sn.length > 2 && (n.includes(sn) || sn.includes(n));
  });
  return partial?.id ?? null;
}

/**
 * Quantity in the item's unit. Uses the item's own pack sizes when the invoice unit is one of them
 * (2 cartons × 10 kg = 20 kg), or the invoice unit is the item's unit; otherwise Claude's conversion.
 */
export function convertQty(line: ReadLine, item: ItemInfo | undefined): { qty: number | null; pack: string | null } {
  const q = line.qty_on_invoice;
  if (item && q != null && line.pack_name) {
    const p = simple(line.pack_name);
    const pack = item.packs.find((k) => simple(k.name) === p);
    if (pack) return { qty: round(q * pack.size), pack: pack.name };
    if (p === simple(item.unit)) return { qty: round(q), pack: null };
  }
  return { qty: line.qty_in_item_unit != null ? round(line.qty_in_item_unit) : null, pack: line.pack_name };
}

/** Prices printed including GST are divided by 1.1. */
export function exGst(price: number, inclGst: boolean): number {
  return round(inclGst ? price / 1.1 : price);
}

/** % change from the current price, one decimal. */
export function priceChangePct(newPrice: number, current: number | null): number | null {
  if (current == null || current <= 0) return null;
  return Math.round(((newPrice - current) / current) * 1000) / 10;
}

/** Same supplier and invoice number, or same supplier, date and total (spec §8 step 5). */
export function findDuplicate(c: Omit<ExistingInvoice, "status">, existing: ExistingInvoice[]): string | null {
  if (!c.supplierId) return null;
  const live = existing.filter((e) => e.id !== c.id && e.supplierId === c.supplierId && !["failed", "undone"].includes(e.status));
  const byNumber = c.invoiceNumber
    ? live.find((e) => e.invoiceNumber && e.invoiceNumber.trim().toLowerCase() === c.invoiceNumber!.trim().toLowerCase())
    : undefined;
  if (byNumber) return byNumber.id;
  const byDateTotal =
    c.invoiceDate && c.total != null
      ? live.find((e) => e.invoiceDate === c.invoiceDate && e.total != null && Math.abs(e.total - c.total!) < 0.005)
      : undefined;
  return byDateTotal?.id ?? null;
}

export interface ProcessContext {
  items: ItemInfo[];
  memory: MatchMemory[];
  currentPrices: Record<string, number>;
  priceAlertPct: number;
}

/** Turns Claude's reading into the lines staff review and the owner-only prices. */
export function processLines(read: ReadInvoice, ctx: ProcessContext): { lines: ProcessedLine[]; prices: ProcessedPrice[] } {
  const items = new Map(ctx.items.map((i) => [i.id, i]));
  const memory = new Map(ctx.memory.map((m) => [m.rawNorm, m]));
  const lines: ProcessedLine[] = [];
  const prices: ProcessedPrice[] = [];

  read.lines.forEach((l, index) => {
    const isProduct = l.line_type === "product";
    const remembered = isProduct ? memory.get(normaliseRawText(l.raw_text)) : undefined;
    let itemId = remembered && items.has(remembered.itemId) ? remembered.itemId : l.matched_item_id;
    if (itemId && !items.has(itemId)) itemId = null; // Claude must only use ids from the list
    const item = itemId ? items.get(itemId) : undefined;
    const lineForQty = remembered?.packName && !l.pack_name ? { ...l, pack_name: remembered.packName } : l;
    const { qty, pack } = isProduct ? convertQty(lineForQty, item) : { qty: null, pack: null };

    const notes: string[] = [];
    if (l.check_note) notes.push(l.check_note);
    if (isProduct && !item) notes.push("New item?");
    if (isProduct && item && (qty == null || qty <= 0)) notes.push("Quantity unclear");
    if (isProduct && l.confidence === "low" && !notes.length) notes.push("Check this line");

    lines.push({
      index,
      rawText: l.raw_text.slice(0, 200),
      lineType: l.line_type,
      matchedItemId: isProduct ? itemId ?? null : null,
      resolution: !isProduct ? "none" : item ? "matched" : "pending",
      qtyOnInvoice: l.qty_on_invoice,
      packName: pack,
      qtyInItemUnit: qty,
      checkNote: notes.length ? Array.from(new Set(notes)).join(" · ") : null,
      page: l.page,
      fromMemory: !!remembered,
    });

    if (isProduct) {
      // Prefer the line total ÷ quantity (exact), else Claude's per-unit price.
      let raw: number | null = null;
      if (l.line_total != null && qty != null && qty > 0) raw = l.line_total / qty;
      else if (l.price_per_item_unit != null) raw = l.price_per_item_unit;
      const unitPrice = raw != null && raw >= 0 ? exGst(raw, read.prices_incl_gst) : null;
      const current = itemId != null ? ctx.currentPrices[itemId] ?? null : null;
      const changePct = unitPrice != null ? priceChangePct(unitPrice, current) : null;
      prices.push({
        index,
        itemId: itemId ?? null,
        unitPrice,
        currentPrice: current,
        changePct,
        flagged: changePct != null && Math.abs(changePct) > ctx.priceAlertPct,
        note: read.prices_incl_gst ? "Price shown incl. GST, divided by 1.1" : null,
      });
    }
  });
  return { lines, prices };
}
