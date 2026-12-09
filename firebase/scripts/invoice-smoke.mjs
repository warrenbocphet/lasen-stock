// Dev check: queues a fake invoice in the emulator and waits for the readInvoice function.
import { initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
process.env.FIREBASE_STORAGE_EMULATOR_HOST ??= '127.0.0.1:9199';
initializeApp({ projectId: 'demo-lasen', storageBucket: 'demo-lasen.appspot.com' });
const db = getFirestore();
const r = db.doc('restaurants/demo');
const id = 'smoke_' + Date.now();
const path = `restaurants/demo/invoices/${id}/page-1.jpg`;
await getStorage().bucket().file(path).save(Buffer.from([0xff, 0xd8, 0xff, 0xd9]), { contentType: 'image/jpeg' });
await r.collection('invoices').doc(id).set({ status: 'queued', pagePaths: [path], pageCount: 1, scannedBy: 'nobody',
  deliveryTradingDate: new Date().toISOString().slice(0, 10), scannedAt: new Date() });
for (let i = 0; i < 40; i++) {
  const d = (await r.collection('invoices').doc(id).get()).data();
  if (['ready', 'failed'].includes(d.status)) {
    const lines = await r.collection('invoiceLines').where('invoiceId', '==', id).get();
    const prices = await r.collection('invoicePrices').where('invoiceId', '==', id).get();
    console.log(d.status, d.supplierName, d.failureReason ?? '', `lines=${lines.size} prices=${prices.size}`);
    lines.docs.forEach(l => console.log(' ', l.data().rawText, '→', l.data().matchedItemId, l.data().qtyInItemUnit, l.data().resolution, l.data().checkNote ?? ''));
    process.exit(0);
  }
  await new Promise(res => setTimeout(res, 500));
}
console.log('timed out'); process.exit(1);
