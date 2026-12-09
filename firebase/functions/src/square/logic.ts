// Square and trading-day rules. Pure, unit-tested (square.test.ts).

/** Wall-clock parts of an instant in a time zone. */
function parts(instant: Date, timeZone: string) {
  const f = new Intl.DateTimeFormat("en-CA", {
    timeZone, year: "numeric", month: "2-digit", day: "2-digit", hour: "2-digit", minute: "2-digit", second: "2-digit", hour12: false,
  });
  const p = Object.fromEntries(f.formatToParts(instant).map((x) => [x.type, x.value]));
  return { y: +p.year, m: +p.month, d: +p.day, h: +p.hour % 24, min: +p.minute, s: +p.second };
}

/** The UTC instant for a local wall-clock time (handles daylight saving). */
export function zonedTime(y: number, m: number, d: number, h: number, min: number, timeZone: string): Date {
  let guess = Date.UTC(y, m - 1, d, h, min);
  for (let i = 0; i < 3; i++) {
    const p = parts(new Date(guess), timeZone);
    const asIfUtc = Date.UTC(p.y, p.m - 1, p.d, p.h, p.min);
    const diff = Date.UTC(y, m - 1, d, h, min) - asIfUtc;
    if (diff === 0) break;
    guess += diff;
  }
  return new Date(guess);
}

/** Trading day an instant belongs to (same rule as the app's TradingDayCalendar). */
export function tradingDateAt(instant: Date, timeZone: string, startMinutes: number): string {
  const p = parts(instant, timeZone);
  const local = new Date(Date.UTC(p.y, p.m - 1, p.d));
  if (p.h * 60 + p.min < startMinutes) local.setUTCDate(local.getUTCDate() - 1);
  return local.toISOString().slice(0, 10);
}

/** [start, end) of a trading day as ISO instants, for the Square orders search. */
export function tradingDayBounds(date: string, timeZone: string, startMinutes: number): { start: string; end: string } {
  const [y, m, d] = date.split("-").map(Number);
  const next = new Date(Date.UTC(y, m - 1, d + 1));
  const h = Math.floor(startMinutes / 60), min = startMinutes % 60;
  return {
    start: zonedTime(y, m, d, h, min, timeZone).toISOString(),
    end: zonedTime(next.getUTCFullYear(), next.getUTCMonth() + 1, next.getUTCDate(), h, min, timeZone).toISOString(),
  };
}

export function addDays(date: string, n: number): string {
  const [y, m, d] = date.split("-").map(Number);
  return new Date(Date.UTC(y, m - 1, d + n)).toISOString().slice(0, 10);
}

type Money = { amount?: number | string } | undefined;
const cents = (m: Money) => Number(m?.amount ?? 0);

export interface SquareOrder {
  location_id?: string;
  state?: string;
  line_items?: {
    catalog_object_id?: string;
    name?: string;
    variation_name?: string;
    quantity?: string;
    modifiers?: { catalog_object_id?: string; name?: string; quantity?: string }[];
  }[];
  net_amounts?: { total_money?: Money; tax_money?: Money; tip_money?: Money; service_charge_money?: Money };
  return_amounts?: { total_money?: Money; tax_money?: Money };
}

export interface SoldLine {
  id: string;
  name: string;
  qty: number;
  isModifier: boolean;
}

/**
 * Net sales ex GST (AUD) and quantities sold per menu item / modifier.
 * Net sales = total − GST − tips − service charges, less returns (ex GST). Only COMPLETED orders of the location.
 */
export function aggregateOrders(orders: SquareOrder[], locationId: string): { netSalesExGst: number; orderCount: number; items: SoldLine[] } {
  let net = 0, count = 0;
  const items = new Map<string, SoldLine>();
  const add = (id: string, name: string, qty: number, isModifier: boolean) => {
    const e = items.get(id);
    if (e) e.qty = Math.round((e.qty + qty) * 1000) / 1000;
    else items.set(id, { id, name, qty, isModifier });
  };
  for (const o of orders) {
    if (o.location_id !== locationId || (o.state && o.state !== "COMPLETED")) continue;
    count++;
    const n = o.net_amounts;
    net += cents(n?.total_money) - cents(n?.tax_money) - cents(n?.tip_money) - cents(n?.service_charge_money);
    net -= cents(o.return_amounts?.total_money) - cents(o.return_amounts?.tax_money);
    for (const li of o.line_items ?? []) {
      const qty = Number(li.quantity ?? "1");
      const variation = li.variation_name && li.variation_name !== "Regular" ? ` (${li.variation_name})` : "";
      add(li.catalog_object_id ?? `name:${li.name ?? "Custom"}`, `${li.name ?? "Custom amount"}${variation}`, qty, false);
      for (const mod of li.modifiers ?? []) {
        add(mod.catalog_object_id ?? `mod:${mod.name}`, mod.name ?? "Modifier", Number(mod.quantity ?? "1") * qty, true);
      }
    }
  }
  return { netSalesExGst: Math.round(net) / 100, orderCount: count, items: [...items.values()] };
}

/** Sections whose closing count was not finished (for the 1:00 am reminder). */
export function missingClosing(sectionsWithCountedItems: string[], finishedClosingSections: string[]): string[] {
  return sectionsWithCountedItems.filter((s) => !finishedClosingSections.includes(s)).sort();
}

/** "Mon 7 Dec" (same as the app). */
export function shortDate(date: string): string {
  const [y, m, d] = date.split("-").map(Number);
  const dt = new Date(Date.UTC(y, m - 1, d));
  const wd = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][dt.getUTCDay()];
  const mo = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][m - 1];
  return `${wd} ${d} ${mo}`;
}
