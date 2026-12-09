// Reads invoice pages with Claude (server side only; the API key never ships in the app).
import Anthropic from "@anthropic-ai/sdk";
import { zodOutputFormat } from "@anthropic-ai/sdk/helpers/zod";
import * as z from "zod/v4";
import type { ItemInfo, ReadInvoice } from "./postprocess";

export const InvoiceSchema = z.object({
  supplier_name: z.string().nullable(),
  invoice_number: z.string().nullable(),
  invoice_date: z.string().nullable().describe("YYYY-MM-DD"),
  total: z.number().nullable().describe("Invoice total as printed"),
  prices_incl_gst: z.boolean().describe("True when the line prices shown include GST"),
  lines: z.array(z.object({
    raw_text: z.string().describe("The line exactly as printed"),
    line_type: z.enum(["product", "freight", "tax", "discount", "other"]),
    matched_item_id: z.string().nullable().describe("An id from the item list, or null"),
    qty_on_invoice: z.number().nullable().describe("Quantity in the invoice's own unit"),
    pack_name: z.string().nullable().describe("The invoice's unit for that quantity: carton, box, bag, tray, kg, L…"),
    qty_in_item_unit: z.number().nullable().describe("Total received in the matched item's unit"),
    price_per_item_unit: z.number().nullable().describe("Price of one of the matched item's unit, as printed (incl. or ex GST)"),
    line_total: z.number().nullable(),
    confidence: z.enum(["high", "medium", "low"]),
    check_note: z.string().nullable().describe("Short note for staff when unsure, e.g. 'Quantity unclear'. Never mention prices."),
    page: z.number().int().nullable().describe("1-based page number"),
  })),
});

export interface Page {
  data: Buffer;
  mediaType: "image/jpeg" | "image/png" | "application/pdf";
}

/** The instructions sent with the pages. Pure, so it is unit-tested. */
export function buildPrompt(items: ItemInfo[], suppliers: string[]): string {
  const list = items
    .map((i) => [i.id, i.name, i.unit, i.packs.map((p) => `${p.name}=${p.size}${i.unit}`).join(",")].join("|"))
    .join("\n");
  return [
    "These are the pages of one supplier invoice for a Vietnamese restaurant in Melbourne, Australia.",
    "Read every line. Do not invent lines.",
    "For each product line, match it to ONE item from the list below only when it is clearly the same product; otherwise matched_item_id is null.",
    "qty_on_invoice and pack_name are the quantity and unit as printed (e.g. 2 and 'carton').",
    "qty_in_item_unit is the total received in the matched item's unit (e.g. 2 cartons of 10 kg, item unit kg → 20; 5 trays of 24 cans, item unit can → 120).",
    "price_per_item_unit is the price of ONE of the matched item's unit as printed (e.g. a 10 kg carton for $42 and unit kg → 4.2).",
    "Set prices_incl_gst to true only if the line prices shown include GST.",
    "Freight, delivery fees, GST/tax and discounts are their own line types.",
    "check_note is a short plain-English note for kitchen staff when something is unclear (e.g. 'Quantity unclear'); never mention prices or money in it.",
    `Known suppliers: ${suppliers.join("; ") || "none yet"}.`,
    "Items (id|name|unit|pack sizes):",
    list,
  ].join("\n");
}

export async function readWithClaude(apiKey: string, model: string, pages: Page[], prompt: string): Promise<ReadInvoice> {
  const client = new Anthropic({ apiKey });
  const content: Anthropic.ContentBlockParam[] = pages.map((p) =>
    p.mediaType === "application/pdf"
      ? { type: "document", source: { type: "base64", media_type: "application/pdf", data: p.data.toString("base64") } }
      : { type: "image", source: { type: "base64", media_type: p.mediaType, data: p.data.toString("base64") } },
  );
  content.push({ type: "text", text: prompt });
  const res = await client.messages.parse({
    model,
    max_tokens: 16000,
    messages: [{ role: "user", content }],
    output_config: { format: zodOutputFormat(InvoiceSchema) },
  });
  if (res.stop_reason === "refusal") throw new Error("refused");
  if (res.stop_reason === "max_tokens") throw new Error("too long");
  if (!res.parsed_output) throw new Error("unparseable");
  return res.parsed_output as ReadInvoice;
}

/**
 * Emulator only: a made-up reading so the whole flow can be tested without an API key.
 * Never used in production (the function fails instead when the key is missing).
 */
export function fakeRead(items: ItemInfo[]): ReadInvoice {
  const pick = (id: string) => items.find((i) => i.id === id);
  const chilli = pick("i_chilli"), onion = pick("i_onion"), ginger = pick("i_ginger");
  return {
    supplier_name: "Fresh Veg Co",
    invoice_number: `FV-${Math.floor(Date.now() / 1000) % 100000}`,
    invoice_date: new Date().toISOString().slice(0, 10),
    total: 77.5,
    prices_incl_gst: false,
    lines: [
      { raw_text: "LONG RED CHILLI 1 BOX 5KG $45.00", line_type: "product", matched_item_id: chilli?.id ?? null,
        qty_on_invoice: 1, pack_name: "box", qty_in_item_unit: 5, price_per_item_unit: 9, line_total: 45,
        confidence: "high", check_note: null, page: 1 },
      { raw_text: "BROWN ONION 1 BAG 10KG $14.00", line_type: "product", matched_item_id: onion?.id ?? null,
        qty_on_invoice: 1, pack_name: "bag", qty_in_item_unit: 10, price_per_item_unit: 1.4, line_total: 14,
        confidence: "high", check_note: null, page: 1 },
      { raw_text: "GINGER 1.5KG $13.50", line_type: "product", matched_item_id: ginger?.id ?? null,
        qty_on_invoice: 1.5, pack_name: "kg", qty_in_item_unit: 1.5, price_per_item_unit: 9, line_total: 13.5,
        confidence: "medium", check_note: "Quantity unclear", page: 1 },
      { raw_text: "THAI BASIL 2 BUNCH $5.00", line_type: "product", matched_item_id: null,
        qty_on_invoice: 2, pack_name: "bunch", qty_in_item_unit: null, price_per_item_unit: null, line_total: 5,
        confidence: "high", check_note: null, page: 1 },
      { raw_text: "DELIVERY FEE $0.00", line_type: "freight", matched_item_id: null, qty_on_invoice: null, pack_name: null,
        qty_in_item_unit: null, price_per_item_unit: null, line_total: 0, confidence: "high", check_note: null, page: 1 },
    ],
  };
}
