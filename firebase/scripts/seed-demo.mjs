// Seeds the demo restaurant into the local Firebase emulator.
// Usage (with the emulator running):  npm run seed
// Refuses to run against a real project: it only talks to the emulator.

import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, FieldValue } from 'firebase-admin/firestore';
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

  console.log(`Seeded restaurant "${RESTAURANT_ID}": ${items.length} items, ${categories.length} categories, ` +
    `${suppliers.length} suppliers, ${recipes.length} recipes, ${people.length} people.`);
  console.log(`Sign in as mai@demo.lasen.au (Owner) or linh@demo.lasen.au (Staff), password ${DEMO_PASSWORD}`);
}

main().catch(e => { console.error(e); process.exit(1); });
