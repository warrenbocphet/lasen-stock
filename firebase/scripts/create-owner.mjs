// Creates the first Owner of a restaurant (the app can only invite people once an Owner exists).
// Usage:
//   node create-owner.mjs --restaurant lasen --email owner@example.com [--name "Owner"]          # emulator
//   node create-owner.mjs --restaurant lasen --email owner@example.com --project <firebase-id>  # real project
// The account gets a random password; a "set your password" email is sent (real project) or the
// link is printed (emulator). The member starts as "invited" and becomes active on first sign-in.
// Run the importer first: the restaurant document must exist.

import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, FieldValue } from 'firebase-admin/firestore';
import { randomBytes } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

export async function createOwner({ db, auth, rid, email, name }) {
  const cleanEmail = (email ?? '').trim().toLowerCase();
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(cleanEmail)) throw new Error('Give a valid --email.');
  const cleanName = (name ?? 'Owner').trim().replace(/\s+/g, ' ') || 'Owner';
  const r = db.doc(`restaurants/${rid}`);
  if (!(await r.get()).exists) throw new Error(`Restaurant "${rid}" doesn't exist. Run the importer first.`);

  let user = await auth.getUserByEmail(cleanEmail).catch(() => null);
  if (user) {
    const other = (await db.doc(`userIndex/${user.uid}`).get()).data()?.restaurantId;
    if (other && other !== rid) throw new Error('This email is already used by another restaurant.');
  } else {
    user = await auth.createUser({ email: cleanEmail, displayName: cleanName, password: randomBytes(24).toString('base64url') });
  }
  const memberRef = r.collection('members').doc(user.uid);
  const existing = (await memberRef.get()).data();
  const batch = db.batch();
  batch.set(memberRef, {
    name: existing?.name ?? cleanName, email: cleanEmail, role: 'owner',
    status: existing?.status === 'active' ? 'active' : 'invited',
    invitedBy: 'setup', invitedAt: FieldValue.serverTimestamp(),
    notificationPrefs: existing?.notificationPrefs ?? { invoiceReady: true, orderCutoff: true, prepIssue: true, missingClose: true },
  }, { merge: true });
  batch.set(db.doc(`userIndex/${user.uid}`), { restaurantId: rid });
  await batch.commit();
  return { uid: user.uid, email: cleanEmail };
}

/** Asks Firebase Auth to send its "reset your password" email, which the person uses to set one. */
async function sendSetPasswordEmail(email, apiKey) {
  const res = await fetch(`https://identitytoolkit.googleapis.com/v1/accounts:sendOobCode?key=${apiKey}`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ requestType: 'PASSWORD_RESET', email }),
  });
  if (!res.ok) throw new Error(`Sending the email failed: ${res.status} ${await res.text()}`);
}

/** The app's public Firebase API key, from the iOS config file. */
function apiKeyFromPlist() {
  const plist = fileURLToPath(new URL('../../ios/LasenStock/GoogleService-Info.plist', import.meta.url));
  return execFileSync('/usr/bin/plutil', ['-extract', 'API_KEY', 'raw', plist], { encoding: 'utf8' }).trim();
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const args = Object.fromEntries(process.argv.slice(2).reduce((acc, a, i, all) => {
    if (a.startsWith('--')) acc.push([a.slice(2), all[i + 1] && !all[i + 1].startsWith('--') ? all[i + 1] : true]);
    return acc;
  }, []));
  if (!args.project) {
    process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
    process.env.FIREBASE_AUTH_EMULATOR_HOST ??= '127.0.0.1:9099';
    console.log('Using the emulator. Add --project <id> for the real project.');
  }
  initializeApp({ projectId: args.project ?? 'demo-lasen' });
  const auth = getAuth();
  const { uid, email } = await createOwner({ db: getFirestore(), auth, rid: args.restaurant ?? 'lasen', email: args.email, name: args.name });
  console.log(`Owner ${email} (${uid}) added to ${args.restaurant ?? 'lasen'}.`);
  if (args.project) {
    await sendSetPasswordEmail(email, apiKeyFromPlist());
    console.log('Sent a "reset your password" email. Use it to set the password, then sign in to the app.');
  } else {
    console.log('Set-password link:', await auth.generatePasswordResetLink(email));
  }
}
