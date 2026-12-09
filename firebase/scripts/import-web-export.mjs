// Imports the old claude.ai web app's export into a restaurant.
//
//   node import-web-export.mjs --dir ../../data --restaurant lasen --name "LA'SEN" [--replace]
//
// Emulator by default. For the real project add:  --project <firebase-project-id>
// (with GOOGLE_APPLICATION_CREDENTIALS pointing at a service account key).
// Items that recipes use but the export lacks are created as NEW placeholders in a
// "Check after import" category, and listed at the end.
import { initializeApp } from 'firebase-admin/app';
import { getFirestore, FieldValue } from 'firebase-admin/firestore';
import { readFileSync, readdirSync, existsSync } from 'node:fs';
import { join } from 'node:path';
import { mapCategory, mapItem, mapRecipe, mapPrices, mapCount, checkExport } from './import-map.mjs';

const args = Object.fromEntries(process.argv.slice(2).reduce((acc, a, i, all) => {
  if (a.startsWith('--')) acc.push([a.slice(2), all[i + 1] && !all[i + 1].startsWith('--') ? all[i + 1] : true]);
  return acc;
}, []));
const dir = args.dir ?? '../../data';
const rid = args.restaurant ?? 'lasen';
if (!args.project) {
  process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
  console.log('Using the emulator. Add --project <id> for the real database.');
}
initializeApp({ projectId: args.project ?? 'demo-lasen' });
const db = getFirestore();

const load = (sub) => {
  const p = join(dir, sub);
  if (!existsSync(p)) return {};
  return Object.fromEntries(readdirSync(p).filter((f) => f.endsWith('.json'))
    .map((f) => [f.replace(/\.json$/, ''), JSON.parse(readFileSync(join(p, f), 'utf8'))]));
};

const cats = load('cats'), items = load('items'), recipes = load('recipes'), counts = load('counts');
const pricesAll = existsSync(join(dir, 'prices/all.json')) ? JSON.parse(readFileSync(join(dir, 'prices/all.json'), 'utf8')) : {};
const problems = checkExport({ cats, items, recipes });

const r = db.doc(`restaurants/${rid}`);
const existing = await r.collection('items').limit(1).get();
if (!existing.empty && !args.replace) {
  console.error(`Restaurant "${rid}" already has items. Re-run with --replace to overwrite matching documents.`);
  process.exit(1);
}

const now = FieldValue.serverTimestamp();
const audit = { createdAt: now, createdBy: 'import', updatedAt: now, updatedBy: 'import' };
const writes = [];
writes.push([r, { name: args.name ?? "LA'SEN", isDemo: false, timeZone: 'Australia/Melbourne', tradingDayStartMinutes: 240,
  priceAlertPct: 5, foodCostTargetPct: 31, ...audit }]);
for (const [id, d] of Object.entries(cats)) writes.push([r.collection('categories').doc(id), { ...mapCategory(id, d), ...audit }]);
for (const [id, d] of Object.entries(items)) writes.push([r.collection('items').doc(id), { ...mapItem(id, d), ...audit }]);
for (const [id, d] of Object.entries(recipes)) writes.push([r.collection('recipes').doc(id), { ...mapRecipe(id, d), ...audit }]);
for (const [id, p] of mapPrices(pricesAll)) writes.push([r.collection('prices').doc(id), { ...p, updatedAt: now, updatedBy: 'import' }]);
for (const d of Object.values(counts)) for (const c of mapCount(d)) {
  const { id, ...rest } = c;
  writes.push([r.collection('counts').doc(id), { ...rest, section: items[d.itemId] ? mapItem(d.itemId, items[d.itemId]).section : 'boh' }]);
}

// Placeholders for items recipes need but the export lacks.
const missing = new Map();
for (const [, d] of Object.entries(recipes)) {
  for (const id of [d.out, ...(d.ings ?? []).map((i) => i.item)]) {
    if (id && !items[id] && !missing.has(id)) missing.set(id, d.section);
  }
}
if (missing.size) {
  for (const section of ['boh', 'foh']) {
    writes.push([r.collection('categories').doc(`import_check_${section}`), { section, name: 'Check after import', sortOrder: 999, isPackaging: false, ...audit }]);
  }
  for (const [id, sec] of missing) {
    const section = String(sec).toLowerCase() === 'foh' || id.startsWith('foh_') ? 'foh' : 'boh';
    const name = id.replace(/^(boh_i_|foh_i_|boh_|foh_|s_)/, '').replace(/_/g, ' ').replace(/^\w/, (c) => c.toUpperCase());
    writes.push([r.collection('items').doc(id), { section, categoryId: `import_check_${section}`, name, unit: 'kg', par: 0,
      countStock: true, sortOrder: 0, isNew: true, alsoCalled: [], packs: [], supplierId: null, ...audit }]);
  }
}

for (let i = 0; i < writes.length; i += 400) {
  const b = db.batch();
  for (const [ref, data] of writes.slice(i, i + 400)) b.set(ref, data, { merge: true });
  await b.commit();
}
console.log(`Imported into "${rid}": ${Object.keys(cats).length} categories, ${Object.keys(items).length} items, ` +
  `${Object.keys(recipes).length} recipes, ${mapPrices(pricesAll).length} prices, ${Object.keys(counts).length} old count docs.`);
if (missing.size) console.log(`Created ${missing.size} placeholder items (NEW badge, "Check after import"): ${[...missing.keys()].join(', ')}`);
if (problems.length) console.log(`${problems.length} problems in the export (see above list in the tests).`);
console.log('Next: add the Owner with inviteStaff (or the seed script pattern), then check Kitchen › Items.');
