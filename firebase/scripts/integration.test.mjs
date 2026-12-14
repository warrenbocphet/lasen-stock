// Integration tests: the real Cloud Functions and rules running in the Firebase emulator.
// Start the emulator (auth, firestore, storage, functions) and run the seed first:
//   npm run seed && npm run test:integration
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';

process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
process.env.FIREBASE_STORAGE_EMULATOR_HOST ??= '127.0.0.1:9199';
process.env.FIREBASE_AUTH_EMULATOR_HOST ??= '127.0.0.1:9099';
initializeApp({ projectId: 'demo-lasen', storageBucket: 'demo-lasen.appspot.com' });
const db = getFirestore();
const r = db.doc('restaurants/demo');
const AUTH = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
const FN = 'http://127.0.0.1:5001/demo-lasen/australia-southeast1';

async function signIn(email) {
  const res = await fetch(`${AUTH}/accounts:signInWithPassword?key=demo`, { method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password: 'lasen-demo-2026', returnSecureToken: true }) });
  return (await res.json()).idToken;
}
async function call(name, data, token) {
  const res = await fetch(`${FN}/${name}`, { method: 'POST',
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) }, body: JSON.stringify({ data }) });
  const j = await res.json();
  if (j.error) { const e = new Error(j.error.message); e.status = j.error.status; throw e; }
  return j.result;
}
const uidOf = (token) => JSON.parse(Buffer.from(token.split('.')[1], 'base64url').toString()).user_id;
async function waitFor(fn, ms = 20000) {
  const end = Date.now() + ms;
  while (Date.now() < end) { const v = await fn(); if (v) return v; await new Promise((s) => setTimeout(s, 300)); }
  throw new Error('timed out');
}

let mai, linh;
before(async () => {
  mai = await signIn('mai@demo.lasen.au');
  linh = await signIn('linh@demo.lasen.au');
  assert.ok(mai && linh, 'Run `npm run seed` with the emulator up first');
});

test('invoice: queued → read by the function → lines for everyone, prices owner-only', async () => {
  const id = `it_${Date.now()}`;
  const path = `restaurants/demo/invoices/${id}/page-1.jpg`;
  await getStorage().bucket().file(path).save(Buffer.from([0xff, 0xd8, 0xff, 0xd9]), { contentType: 'image/jpeg' });
  await r.collection('invoices').doc(id).set({ status: 'queued', pagePaths: [path], pageCount: 1, scannedBy: uidOf(linh),
    deliveryTradingDate: '2026-12-08', scannedAt: new Date() });
  const inv = await waitFor(async () => { const d = (await r.collection('invoices').doc(id).get()).data(); return ['ready', 'failed'].includes(d.status) && d; });
  assert.equal(inv.status, 'ready');
  assert.equal(inv.supplierId, 'sup_freshveg');
  const lines = (await r.collection('invoiceLines').where('invoiceId', '==', id).get()).docs.map((d) => d.data());
  assert.equal(lines.length, 5);
  const chilli = lines.find((l) => l.matchedItemId === 'i_chilli');
  assert.equal(chilli.qtyInItemUnit, 5);                       // 1 box × 5 kg from the item's pack size
  for (const l of lines) assert.ok(!(l.checkNote ?? '').includes('$'), 'staff notes never show prices');
  for (const l of lines) assert.equal(l.unitPrice, undefined);   // prices are never on the lines staff can read
  const prices = (await r.collection('invoicePrices').where('invoiceId', '==', id).get()).docs.map((d) => d.data());
  assert.ok(prices.some((p) => p.kind === 'total' && p.total === 77.5));
  const chilliPrice = prices.find((p) => p.itemId === 'i_chilli');
  assert.equal(chilliPrice.currentPrice, 8.2);
  assert.equal(chilliPrice.flagged, true);                     // $9 vs $8.20 is above the 5% threshold
});

test('invoice: the same invoice again is flagged as a duplicate', async () => {
  const ids = [`dup1_${Date.now()}`, `dup2_${Date.now()}`];
  for (const id of ids) {
    const path = `restaurants/demo/invoices/${id}/page-1.jpg`;
    await getStorage().bucket().file(path).save(Buffer.from([1]), { contentType: 'image/jpeg' });
    await r.collection('invoices').doc(id).set({ status: 'queued', pagePaths: [path], deliveryTradingDate: '2026-12-08', scannedAt: new Date() });
    await waitFor(async () => (await r.collection('invoices').doc(id).get()).data().status === 'ready');
  }
  const second = (await r.collection('invoices').doc(ids[1]).get()).data();
  assert.ok(second.duplicateOf, 'second scan should point at an earlier one');
});

test('accounts: only an Owner invites; guardrails hold on the server', async () => {
  await assert.rejects(call('inviteStaff', { name: 'X', email: 'x@y.com', role: 'staff' }, linh), { status: 'PERMISSION_DENIED' });
  const res = await call('inviteStaff', { name: 'Quang', email: `quang${Date.now()}@demo.lasen.au`, role: 'staff' }, mai);
  const m = (await r.collection('members').doc(res.uid).get()).data();
  assert.equal(m.status, 'invited');
  await assert.rejects(call('setRole', { uid: uidOf(mai), role: 'staff' }, mai), { status: 'FAILED_PRECONDITION' });
  await assert.rejects(call('removeAccess', { uid: uidOf(mai) }, mai), { status: 'FAILED_PRECONDITION' });
  await call('removeAccess', { uid: res.uid }, mai);
  assert.equal((await r.collection('members').doc(res.uid).get()).data().status, 'removed');
  await call('restoreAccess', { uid: res.uid }, mai);
  assert.equal((await r.collection('members').doc(res.uid).get()).data().status, 'invited');
});

test('shared device: right PIN signs in as that person; 5 wrong tries lock it for a minute', async () => {
  const dev = await call('enableSharedDevice', { name: 'Test phone' }, mai);
  const ok = await call('unlockWithPin', { ...dev, pin: '2580' });
  assert.equal(ok.name, 'Linh');
  assert.ok(ok.token);
  for (let i = 0; i < 5; i++) await assert.rejects(call('unlockWithPin', { ...dev, pin: '9999' }), { status: 'NOT_FOUND' });
  await assert.rejects(call('unlockWithPin', { ...dev, pin: '2580' }), { status: 'RESOURCE_EXHAUSTED' });
  await call('disableSharedDevice', { deviceId: dev.deviceId }, mai);
  await assert.rejects(call('unlockWithPin', { ...dev, pin: '2580' }), { status: 'PERMISSION_DENIED' });
});

test('PINs: simple and taken PINs are refused', async () => {
  await assert.rejects(call('setMyPin', { pin: '1234' }, linh), { status: 'FAILED_PRECONDITION' });
  await assert.rejects(call('setMyPin', { pin: '2468' }, linh), { status: 'ALREADY_EXISTS' });   // Mai's
});

test('importer refuses to overwrite a restaurant that has items', () => {
  assert.throws(() => execFileSync('node', ['import-web-export.mjs', '--dir', '../../data', '--restaurant', 'demo'], { stdio: 'pipe' }));
});

test('first Owner: created as invited Owner, rerun is safe, email from another restaurant is refused', async () => {
  const { createOwner } = await import('./create-owner.mjs');
  const { getAuth } = await import('firebase-admin/auth');
  const auth = getAuth();
  const run = Date.now();
  const rid = `setup_test_${run}`;
  const first = `first${run}@owner.test`;
  await db.doc(`restaurants/${rid}`).set({ name: 'Setup test', isDemo: false });
  await assert.rejects(createOwner({ db, auth, rid: 'no_such_place', email: first }), /Run the importer first/);
  await assert.rejects(createOwner({ db, auth, rid, email: 'not-an-email' }), /valid --email/);

  const { uid } = await createOwner({ db, auth, rid, email: ` ${first.toUpperCase()} `, name: 'Lan' });
  const m = (await db.doc(`restaurants/${rid}/members/${uid}`).get()).data();
  assert.equal(m.role, 'owner');
  assert.equal(m.status, 'invited');
  assert.equal(m.email, first);
  assert.equal((await db.doc(`userIndex/${uid}`).get()).data().restaurantId, rid);

  // Rerun after they've signed in keeps them active and keeps their name and settings.
  await db.doc(`restaurants/${rid}/members/${uid}`).update({ status: 'active', notificationPrefs: { invoiceReady: false } });
  const again = await createOwner({ db, auth, rid, email: first, name: 'Other' });
  assert.equal(again.uid, uid);
  const m2 = (await db.doc(`restaurants/${rid}/members/${uid}`).get()).data();
  assert.equal(m2.status, 'active');
  assert.equal(m2.name, 'Lan');
  assert.deepEqual(m2.notificationPrefs, { invoiceReady: false });

  await assert.rejects(createOwner({ db, auth, rid: 'demo', email: first }), /another restaurant/);
});

test('emails: invite sends a set-password email; forgot password never reveals accounts and is rate-limited', async () => {
  const outbox = async (to) => (await db.collection('devOutbox').where('to', '==', to).get()).docs.map((d) => d.data());
  const email = `ngoc${Date.now()}@demo.lasen.au`;
  const res = await call('inviteStaff', { name: 'Ngọc Anh', email, role: 'staff' }, mai);
  assert.equal(res.emailSent, true);
  let mails = await outbox(email);
  assert.equal(mails.length, 1);
  assert.equal(mails[0].kind, 'invite');
  assert.match(mails[0].subject, /invited to LASEN \(Demo\) Stock Control/);
  assert.match(mails[0].text, /^Hi Ngọc,/);
  assert.match(mails[0].text, /[?&]mode=resetPassword(&|$)/m);
  assert.match(mails[0].text, /[?&]oobCode=[\w-]+/);

  // Signed out "Forgot password?": same answer whether or not the email has an account.
  assert.deepEqual(await call('requestPasswordEmail', { email: `nobody${Date.now()}@demo.lasen.au` }), { ok: true });
  assert.deepEqual(await call('requestPasswordEmail', { email }), { ok: true });
  assert.equal((await outbox(email)).length, 1, 'second email within a minute is held back');
  await assert.rejects(call('requestPasswordEmail', { email: 'not an email' }), { status: 'INVALID_ARGUMENT' });

  // Removed people get nothing.
  await db.doc(`serverState/mail_${res.uid}`).delete();
  await call('removeAccess', { uid: res.uid }, mai);
  assert.deepEqual(await call('requestPasswordEmail', { email }), { ok: true });
  assert.equal((await outbox(email)).length, 1);

  // Restored and still invited: the email uses the invite wording again.
  await call('restoreAccess', { uid: res.uid }, mai);
  await call('requestPasswordEmail', { email: email.toUpperCase() });
  mails = await outbox(email);
  assert.equal(mails.length, 2);
  assert.ok(mails.every((m) => m.kind === 'invite'));
});
