import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { mapCategory, mapItem, mapRecipe, mapPrices, mapCount, checkExport } from './import-map.mjs';

const load = (dir) => Object.fromEntries(readdirSync(new URL(`../../data/${dir}/`, import.meta.url))
  .filter((f) => f.endsWith('.json')).map((f) => [f.replace(/\.json$/, ''), JSON.parse(readFileSync(new URL(`../../data/${dir}/${f}`, import.meta.url)))]));

test('categories: lowercase section, packaging flagged', () => {
  assert.deepEqual(mapCategory('kil68wmitdmndhqwthdi', { name: 'Packaging', ord: 0, section: 'FOH' }),
    { section: 'foh', name: 'Packaging', sortOrder: 0, isPackaging: true });
  assert.equal(mapCategory('boh_dry', { name: 'Dry Ingredients', ord: 20, section: 'BOH' }).isPackaging, false);
});

test('items: off → not counted, missing order → 0, low kept', () => {
  const i = mapItem('s_foil', { cat: 'kil68wmitdmndhqwthdi', name: 'All Purpose Foil', off: false, ord: 0, par: 0.5, section: 'FOH', unit: 'roll' });
  assert.deepEqual([i.section, i.countStock, i.par, i.unit, i.sortOrder], ['foh', true, 0.5, 'roll', 0]);
  const brisket = mapItem('boh_beef_brisket', { cat: 'boh_proteins', name: 'Beef brisket', section: 'BOH', unit: 'kg', par: 0, off: true, low: true });
  assert.equal(brisket.countStock, false);
  assert.ok(brisket.lowAt);
  assert.equal(mapItem('x', { name: 'X', section: 'BOH' }).unit, 'pcs');
});

test('recipes: out/outQty → yield, ings → ingredients', () => {
  const r = mapRecipe('rc_bbh', { ings: [{ item: 'a', qty: 1 }, { item: 'b', qty: '0.5' }, { item: '', qty: 1 }], name: 'BBH Master Paste',
    note: '', ord: 19, out: 's_bbh_master_paste', outEst: false, outQty: 2, section: 'BOH' });
  assert.deepEqual(r.ingredients, [{ itemId: 'a', qty: 1 }, { itemId: 'b', qty: 0.5 }]);
  assert.deepEqual([r.yieldItemId, r.yieldQty, r.yieldIsEstimate, r.sortOrder], ['s_bbh_master_paste', 2, false, 19]);
  assert.equal(mapRecipe('x', { name: 'No output', ings: [] }).yieldItemId, null);
});

test('prices skip zero and junk', () => {
  assert.deepEqual(mapPrices({ p: { a: 1.4, b: 0, c: 'x', d: '2.5' } }), [['a', { pricePerUnit: 1.4, source: 'import' }], ['d', { pricePerUnit: 2.5, source: 'import' }]]);
});

test('old counts become opening and closing entries', () => {
  const e = mapCount({ date: '2026-12-05', itemId: 'boh_chips', open: 12, close: 4, recv: 10 });
  assert.deepEqual(e.map((x) => [x.id, x.kind, x.value]), [['2026-12-05_opening_boh_chips', 'opening', 12], ['2026-12-05_closing_boh_chips', 'closing', 4]]);
  assert.equal(mapCount({ date: 'd', itemId: 'i' }).length, 0);
});

test('the real 30 Nov export maps completely', () => {
  const cats = load('cats'), items = load('items'), recipes = load('recipes');
  assert.equal(Object.keys(items).length, 182);
  assert.equal(Object.keys(recipes).length, 37);
  const problems = checkExport({ cats, items, recipes });
  console.log(problems.length ? `  export problems:\n  - ${problems.join('\n  - ')}` : '  export: no problems');
  for (const [id, d] of Object.entries(items)) {
    const m = mapItem(id, d);
    assert.ok(['foh', 'boh'].includes(m.section) && m.name && m.unit, id);
  }
  const prices = mapPrices(JSON.parse(readFileSync(new URL('../../data/prices/all.json', import.meta.url))));
  assert.ok(prices.length > 100);
});
