// Seeds the demo restaurant into the local Firebase emulator.
// Usage (with the emulator running):  npm run seed
// Refuses to run against a real project: it only talks to the emulator.

import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, FieldValue } from 'firebase-admin/firestore';
import { scryptSync, randomBytes } from 'node:crypto';
import {
  RESTAURANT_ID, restaurant, people, DEMO_PASSWORD, suppliers, categories, items, recipes,
} from './demo-data.mjs';

process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
process.env.FIREBASE_AUTH_EMULATOR_HOST ??= '127.0.0.1:9099';
if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
  throw new Error('Emulator hosts not set; refusing to seed a real project.');
}

initializeApp({ projectId: 'demo-lasen' });
const auth = getAuth();
const db = getFirestore();
const now = FieldValue.serverTimestamp();
const r = db.collection('restaurants').doc(RESTAURANT_ID);

async function upsertUser(p) {
  try {
    const existing = await auth.getUserByEmail(p.email);
    await auth.updateUser(existing.uid, { password: DEMO_PASSWORD, displayName: p.name, disabled: p.status === 'removed' });
    return existing.uid;
  } catch {
    const u = await auth.createUser({
      email: p.email, password: DEMO_PASSWORD, displayName: p.name, disabled: p.status === 'removed',
    });
    return u.uid;
  }
}

async function main() {
  const uids = {};
  for (const p of people) uids[p.key] = await upsertUser(p);
  const owner = uids.mai;
  const audit = { createdAt: now, createdBy: owner, updatedAt: now, updatedBy: owner };

  await r.set({ ...restaurant, ...audit });

  const batch = db.batch();
  for (const p of people) {
    batch.set(r.collection('members').doc(uids[p.key]), {
      name: p.name, email: p.email, role: p.role, status: p.status,
      notificationPrefs: { invoiceReady: true, orderCutoff: true, prepIssue: p.role === 'owner', missingClose: p.role === 'owner' },
      ...audit,
    });
    batch.set(db.collection('userIndex').doc(uids[p.key]), { restaurantId: RESTAURANT_ID });
  }
  for (const s of suppliers) {
    const { id, ...rest } = s;
    batch.set(r.collection('suppliers').doc(id), { ...rest, ...audit });
  }
  for (const c of categories) {
    const { id, ...rest } = c;
    batch.set(r.collection('categories').doc(id), { isPackaging: false, ...rest, ...audit });
  }
  const order = {};
  for (const it of items) {
    const { id, price, ...rest } = it;
    order[rest.categoryId] = (order[rest.categoryId] ?? -1) + 1;
    batch.set(r.collection('items').doc(id), { ...rest, isNew: false, sortOrder: order[rest.categoryId], ...audit });
    if (price !== undefined) {
      batch.set(r.collection('prices').doc(id), { pricePerUnit: price, source: 'manual', updatedAt: now, updatedBy: owner });
    }
  }
  for (const rc of recipes) {
    const { id, ...rest } = rc;
    batch.set(r.collection('recipes').doc(id), {
      notes: '', yieldIsEstimate: false, isDish: false, ...rest, ...audit,
    });
  }
  await batch.commit();

  // Sample stock history so Opening shows pre-filled values: yesterday's closing and a delivery today.
  const tradingDate = (offsetDays) => {
    const now = new Date(Date.now() - 4 * 3600 * 1000 + offsetDays * 86400 * 1000); // 4 am cut-off
    return new Intl.DateTimeFormat('en-CA', { timeZone: 'Australia/Melbourne' }).format(now);
  };
  const yesterday = tradingDate(-1), today = tradingDate(0);
  const linh = uids.linh;
  const history = db.batch();
  const closings = { i_crispypork: 1.5, i_beefbones: 6, i_chilli: 0.5, i_onion: 3, i_ginger: 0.4, i_chillipaste: 2,
    i_hoisin: 1, i_fishsauce: 2, i_chips: 4, i_pepsi: 6, i_pepsimax: 3, i_lemonade: 5, i_milk: 1, i_coffee: 1 };
  for (const [itemId, value] of Object.entries(closings)) {
    const item = items.find(i => i.id === itemId);
    history.set(r.collection('counts').doc(`${yesterday}_closing_${itemId}`), {
      itemId, section: item.section, tradingDate: yesterday, kind: 'closing', value, state: 'confirmed',
      countedBy: linh, countedAt: new Date(Date.now() - 20 * 3600 * 1000), checkConfirmed: false, lastChange: null,
    });
  }
  history.set(r.collection('deliveries').doc('demo_delivery_onion'), {
    itemId: 'i_onion', tradingDate: today, qty: 10, supplierName: 'Fresh Veg Co', invoiceId: null,
    confirmedAt: new Date(Date.now() - 3600 * 1000), undoneAt: null,
  });
  const plannedAt = new Date(Date.now() - 12 * 3600 * 1000);
  const prepTask = (id, data) => history.set(r.collection('prepTasks').doc(id), {
    tradingDate: today, section: 'boh', plannedBy: uids.minh, plannedAt, status: 'todo', ...data });
  prepTask(`${today}_rc_beefpho`, { recipeId: 'rc_beefpho', batches: 1.5, title: 'Beef Pho stock', sortOrder: 0 });
  prepTask(`${today}_rc_chillipaste`, { recipeId: 'rc_chillipaste', batches: 0.5, title: 'Chilli Paste', sortOrder: 2 });
  prepTask(`${today}_custom_defrost`, { customText: 'Defrost beef brisket', title: 'Defrost beef brisket', sortOrder: 9,
    status: 'done', doneBy: uids.linh, doneAt: new Date() });
  await history.commit();

  // Demo PINs for shared-device mode (same salted scrypt format as the server).
  const hash = (pin) => { const salt = randomBytes(16).toString('hex'); return `${salt}:${scryptSync(pin, salt, 32).toString('hex')}`; };
  const demoPins = { mai: '2468', linh: '2580', minh: '1357' };
  await db.doc(`serverSecrets/${RESTAURANT_ID}`).set({
    pins: Object.fromEntries(Object.entries(demoPins).map(([k, pin]) => [uids[k], hash(pin)])),
  }, { merge: true });
  for (const k of Object.keys(demoPins)) await r.collection('members').doc(uids[k]).set({ pinSet: true }, { merge: true });
  console.log('Demo PINs: Mai 2468, Linh 2580, Minh 1357');

  console.log(`Seeded restaurant "${RESTAURANT_ID}": ${items.length} items, ${categories.length} categories, ` +
    `${suppliers.length} suppliers, ${recipes.length} recipes, ${people.length} people.`);
  console.log(`Sign in as mai@demo.lasen.au (Owner) or linh@demo.lasen.au (Staff), password ${DEMO_PASSWORD}`);
}

main().catch(e => { console.error(e); process.exit(1); });
