// Dev check of the account functions in the emulator.
const AUTH = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
const FN = 'http://127.0.0.1:5001/demo-lasen/australia-southeast1';
async function signIn(email) {
  const r = await fetch(`${AUTH}/accounts:signInWithPassword?key=demo`, { method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password: 'lasen-demo-2026', returnSecureToken: true }) });
  return (await r.json()).idToken;
}
async function call(name, data, token) {
  const r = await fetch(`${FN}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: JSON.stringify({ data }) });
  const j = await r.json();
  return j.error ? `ERROR ${j.error.status}: ${j.error.message}` : j.result;
}
const mai = await signIn('mai@demo.lasen.au');
const linh = await signIn('linh@demo.lasen.au');
const me = JSON.parse(Buffer.from(mai.split('.')[1], 'base64url').toString()).user_id;
console.log('staff invites →', await call('inviteStaff', { name: 'Test', email: 'x@y.com', role: 'staff' }, linh));
console.log('owner invites →', await call('inviteStaff', { name: 'Quang', email: `quang${Date.now()}@demo.lasen.au`, role: 'staff' }, mai));
console.log('last owner → staff →', await call('setRole', { uid: me, role: 'staff' }, mai));
console.log('remove self →', await call('removeAccess', { uid: me }, mai));
const dev = await call('enableSharedDevice', { name: 'Kitchen phone' }, mai);
console.log('enable shared →', dev.deviceId ? 'device ok' : dev);
console.log('wrong PIN →', await call('unlockWithPin', { ...dev, pin: '9999' }));
const ok = await call('unlockWithPin', { ...dev, pin: '2580' });
console.log('Linh PIN →', ok.name, ok.role, ok.token ? 'token ok' : ok);
console.log('bad device secret →', await call('unlockWithPin', { ...dev, deviceSecret: 'nope', pin: '2580' }));
console.log('simple PIN →', await call('setMyPin', { pin: '1234' }, linh));
console.log('taken PIN →', await call('setMyPin', { pin: '2468' }, linh));
