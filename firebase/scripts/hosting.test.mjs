// Apple's app-site association file (served by Firebase Hosting on both project domains).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const aasa = JSON.parse(readFileSync(new URL('../hosting/.well-known/apple-app-site-association', import.meta.url), 'utf8'));
const yml = readFileSync(new URL('../../ios/project.yml', import.meta.url), 'utf8');
const APP = '43QHU5F5NK.au.lasen.stock';

test('passwords saved on the project sites are offered in the app', () => {
  assert.deepEqual(aasa.webcredentials.apps, [APP]);
  assert.match(yml, /webcredentials:lasen-superapp\.firebaseapp\.com/);
  assert.match(yml, /DEVELOPMENT_TEAM: 43QHU5F5NK/);
  assert.match(yml, /PRODUCT_BUNDLE_IDENTIFIER: au\.lasen\.stock\n/);
});

test("only Firebase's set-password link opens the app", () => {
  const [d] = aasa.applinks.details;
  assert.deepEqual(d.appIDs, [APP]);
  assert.deepEqual(d.components.map(({ comment, ...c }) => c), [{ '/': '/__/auth/action', '?': { mode: 'resetPassword' } }]);
  assert.match(yml, /applinks:lasen-superapp\.firebaseapp\.com/);
});

test('only Simulator builds use the local emulator; a real iPhone always uses the live project', () => {
  assert.match(yml, /"SWIFT_ACTIVE_COMPILATION_CONDITIONS\[sdk=iphonesimulator\*\]": DEBUG USE_EMULATOR/);
  assert.doesNotMatch(yml, /^\s*SWIFT_ACTIVE_COMPILATION_CONDITIONS: DEBUG USE_EMULATOR/m);
});
