// Security-rule tests. Run with the Firestore emulator up:  npm run test:rules
// Checks the spec §4 promise: a Staff session never receives price, cost or sales data.

import { test, before, after } from 'node:test';
import { readFileSync } from 'node:fs';
import {
  initializeTestEnvironment, assertSucceeds, assertFails,
} from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc, updateDoc } from 'firebase/firestore';

let env;
const R = 'restaurants/r1';

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-lasen-rules',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'), host: '127.0.0.1', port: 8080 },
  });
  await env.withSecurityRulesDisabled(async ctx => {
    const db = ctx.firestore();
    await setDoc(doc(db, R), { name: 'Test', isDemo: true, tradingDayStartMinutes: 240, priceAlertPct: 5 });
    await setDoc(doc(db, `${R}/members/owner`), { role: 'owner', status: 'active', name: 'O' });
    await setDoc(doc(db, `${R}/members/staff`), { role: 'staff', status: 'active', name: 'S' });
    await setDoc(doc(db, `${R}/members/gone`), { role: 'staff', status: 'removed', name: 'G' });
    await setDoc(doc(db, `${R}/members/new`), { role: 'staff', status: 'invited', name: 'N' });
    await setDoc(doc(db, `${R}/items/i1`), { name: 'Onion', unit: 'kg' });
    await setDoc(doc(db, `${R}/prices/i1`), { pricePerUnit: 1.4 });
    await setDoc(doc(db, `${R}/sales/2026-12-07`), { netSalesExGst: 2000 });
    await setDoc(doc(db, 'userIndex/staff'), { restaurantId: 'r1' });
  });
});

after(async () => { await env?.cleanup(); });

const as = uid => env.authenticatedContext(uid).firestore();

test('staff can read and write stock data', async () => {
  await assertSucceeds(getDoc(doc(as('staff'), `${R}/items/i1`)));
  await assertSucceeds(setDoc(doc(as('staff'), `${R}/counts/c1`), { value: 2 }));
});

test('staff can never read prices or sales', async () => {
  await assertFails(getDoc(doc(as('staff'), `${R}/prices/i1`)));
  await assertFails(getDoc(doc(as('staff'), `${R}/sales/2026-12-07`)));
  await assertFails(setDoc(doc(as('staff'), `${R}/prices/i1`), { pricePerUnit: 0 }));
});

test('owner can read prices and sales', async () => {
  await assertSucceeds(getDoc(doc(as('owner'), `${R}/prices/i1`)));
  await assertSucceeds(getDoc(doc(as('owner'), `${R}/sales/2026-12-07`)));
});

test('removed and signed-out people see nothing', async () => {
  await assertFails(getDoc(doc(as('gone'), `${R}/items/i1`)));
  await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), `${R}/items/i1`)));
});

test('unknown collections are closed', async () => {
  await assertFails(setDoc(doc(as('staff'), `${R}/team/x`), { name: 'roster' }));
});

test('only the owner changes restaurant settings, and only allowed fields', async () => {
  await assertFails(updateDoc(doc(as('staff'), R), { priceAlertPct: 10 }));
  await assertSucceeds(updateDoc(doc(as('owner'), R), { priceAlertPct: 10 }));
  await assertFails(updateDoc(doc(as('owner'), R), { isDemo: false }));
});

test('people can save their own push token, not someone else\'s', async () => {
  await assertSucceeds(updateDoc(doc(as('staff'), `${R}/members/staff`), { fcmTokens: ['tok'] }));
  await assertFails(updateDoc(doc(as('staff'), `${R}/members/owner`), { fcmTokens: ['tok'] }));
});

test('server-only collections are closed to everyone in the app', async () => {
  await assertFails(getDoc(doc(as('owner'), 'serverSecrets/r1')));
  await assertFails(getDoc(doc(as('owner'), 'serverState/x')));
});

test('people cannot change their own role', async () => {
  await assertFails(updateDoc(doc(as('staff'), `${R}/members/staff`), { role: 'owner' }));
  await assertSucceeds(updateDoc(doc(as('staff'), `${R}/members/staff`), { notificationPrefs: { orderCutoff: false } }));
});

test('an invited person can accept their own invite, nothing more', async () => {
  await assertSucceeds(updateDoc(doc(as('new'), `${R}/members/new`), { status: 'active', activatedAt: 1 }));
  await assertFails(updateDoc(doc(as('gone'), `${R}/members/gone`), { status: 'active' }));
});

test('userIndex is readable only by its owner', async () => {
  await assertSucceeds(getDoc(doc(as('staff'), 'userIndex/staff')));
  await assertFails(getDoc(doc(as('owner'), 'userIndex/staff')));
});
