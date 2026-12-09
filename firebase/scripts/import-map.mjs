// Maps the old claude.ai web app's export (one JSON file per document) to the iOS app's data model.
// Pure functions: tested in import.test.mjs.

export const PACKAGING_CATEGORY_IDS = new Set(['kil68wmitdmndhqwthdi']);
const lower = (s) => String(s ?? '').toLowerCase();
const num = (v) => (typeof v === 'number' && isFinite(v) ? v : (typeof v === 'string' && v.trim() !== '' && isFinite(+v) ? +v : null));

export function mapCategory(id, d) {
  return {
    section: lower(d.section) === 'foh' ? 'foh' : 'boh',
    name: String(d.name ?? id).trim(),
    sortOrder: num(d.ord) ?? 0,
    isPackaging: PACKAGING_CATEGORY_IDS.has(id) || /packag/i.test(d.name ?? ''),
  };
}

export function mapItem(id, d, now = new Date()) {
  const out = {
    section: lower(d.section) === 'foh' ? 'foh' : 'boh',
    categoryId: d.cat ?? null,
    name: String(d.name ?? id).trim(),
    unit: String(d.unit ?? 'pcs').trim() || 'pcs',
    par: num(d.par) ?? 0,
    countStock: d.off !== true,
    sortOrder: num(d.ord) ?? 0,
    isNew: false,
    alsoCalled: [],
    packs: [],
    supplierId: null,
  };
  if (d.low === true) Object.assign(out, { lowAt: now, lowBy: 'import' });
  return out;
}

export function mapRecipe(id, d) {
  return {
    section: lower(d.section) === 'foh' ? 'foh' : 'boh',
    name: String(d.name ?? id).trim(),
    notes: String(d.note ?? '').trim(),
    yieldItemId: d.out || null,
    yieldQty: num(d.outQty),
    yieldIsEstimate: d.outEst === true,
    isDish: false,
    sortOrder: num(d.ord) ?? 0,
    ingredients: (d.ings ?? []).filter((i) => i && i.item && num(i.qty) != null).map((i) => ({ itemId: i.item, qty: num(i.qty) })),
  };
}

/** prices/all {p: {itemId: price}} → [[itemId, {pricePerUnit, source}]] (zero and invalid prices skipped). */
export function mapPrices(all) {
  return Object.entries(all?.p ?? {})
    .filter(([, v]) => num(v) != null && num(v) > 0)
    .map(([id, v]) => [id, { pricePerUnit: num(v), source: 'import' }]);
}

/** Old counts {date, itemId, open?, close?} → new count entries (opening already includes deliveries). */
export function mapCount(d, by = 'import') {
  const out = [];
  const base = { itemId: d.itemId, tradingDate: d.date, state: 'confirmed', countedBy: by, countedAt: null, checkConfirmed: true, lastChange: null };
  if (num(d.open) != null) out.push({ id: `${d.date}_opening_${d.itemId}`, ...base, kind: 'opening', value: num(d.open) });
  if (num(d.close) != null) out.push({ id: `${d.date}_closing_${d.itemId}`, ...base, kind: 'closing', value: num(d.close) });
  return out;
}

/** Problems worth reporting before an import (missing categories, ingredients that don't exist…). */
export function checkExport({ cats, items, recipes }) {
  const problems = [];
  const catIds = new Set(Object.keys(cats)), itemIds = new Set(Object.keys(items));
  for (const [id, d] of Object.entries(items)) if (!catIds.has(d.cat)) problems.push(`Item ${id} (${d.name}) has unknown category ${d.cat}`);
  for (const [id, d] of Object.entries(recipes)) {
    if (d.out && !itemIds.has(d.out)) problems.push(`Recipe ${id} (${d.name}) makes unknown item ${d.out}`);
    for (const i of d.ings ?? []) if (!itemIds.has(i.item)) problems.push(`Recipe ${id} (${d.name}) uses unknown item ${i.item}`);
  }
  return problems;
}
