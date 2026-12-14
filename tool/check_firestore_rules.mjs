import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';

const project = process.argv[2] ?? 'demo-last-parcel';
const auth = 'http://127.0.0.1:9099';
const identity = `${auth}/identitytoolkit.googleapis.com/v1/accounts`;
const database = `projects/${project}/databases/(default)`;
const documents = `http://127.0.0.1:8180/v1/${database}/documents`;

async function post(url, body, token) {
  return fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: JSON.stringify(body),
  });
}

async function identityCall(method, body) {
  const response = await post(`${identity}:${method}?key=local-emulator-key`, body);
  assert.equal(response.status, 200, `Auth ${method} failed`);
  return response.json();
}

const password = randomUUID();
const email = `rules-${randomUUID()}@example.test`;
const unverified = await identityCall('signUp', { email, password, returnSecureToken: true });
const uid = unverified.localId;
const outsider = await identityCall('signUp', {
  email: `rules-${randomUUID()}@example.test`, password, returnSecureToken: true,
});
async function verify(account, address) {
  await identityCall('sendOobCode', { idToken: account.idToken, requestType: 'VERIFY_EMAIL' });
  const response = await fetch(`${auth}/emulator/v1/projects/${project}/oobCodes`);
  assert.equal(response.status, 200);
  const { oobCodes } = await response.json();
  const code = oobCodes.find(entry => entry.email === address)?.oobCode;
  assert.ok(code, 'Missing verification link');
  await identityCall('update', { oobCode: code });
  return identityCall('signInWithPassword', { email: address, password, returnSecureToken: true });
}

const verified = await verify(unverified, email);
const otherVerified = await verify(outsider, outsider.email);
async function write(token, revision, payload = '{}', schema = 1) {
  return post(`${documents}:commit`, {
    writes: [{
      update: {
        name: `${database}/documents/saves/${uid}`,
        fields: {
          schemaVersion: { integerValue: String(schema) },
          contentVersion: { integerValue: '1' },
          revision: { integerValue: String(revision) },
          commitId: { stringValue: 'abcdefghijklmnopqrstuvwx' },
          payload: { stringValue: payload },
          summary: { mapValue: { fields: { day: { integerValue: '1' }, coins: { integerValue: '50' } } } },
        },
      },
      updateTransforms: [{ fieldPath: 'updatedAt', setToServerValue: 'REQUEST_TIME' }],
    }],
  }, token);
}

async function get(path, token) {
  return fetch(`${documents}/${path}`, { headers: { Authorization: `Bearer ${token}` } });
}

assert.equal((await write(unverified.idToken, 1)).status, 403, 'unverified owner write');
assert.equal((await write(verified.idToken, 1)).status, 200, 'owner create');
assert.equal((await get(`saves/${uid}`, verified.idToken)).status, 200, 'owner get');
assert.equal((await get(`saves/${uid}`, otherVerified.idToken)).status, 403, 'other uid get');
assert.equal((await write(otherVerified.idToken, 2)).status, 403, 'other uid write');
assert.equal((await get('saves', verified.idToken)).status, 403, 'collection list');
assert.equal((await write(verified.idToken, 3)).status, 403, 'skipped revision');
assert.equal((await write(verified.idToken, 2, 'a'.repeat(65537))).status, 403, 'oversize payload');
assert.equal((await write(verified.idToken, 2)).status, 200, 'owner update');
assert.equal((await write(verified.idToken, 3, '{}', 2)).status, 200, 'schema two update');
assert.equal((await write(verified.idToken, 4, '{}', 3)).status, 200, 'schema three update');
assert.equal((await write(verified.idToken, 5, '{}', 4)).status, 200, 'schema four update');
assert.equal((await write(verified.idToken, 6, '{}', 5)).status, 200, 'schema five update');
assert.equal((await write(verified.idToken, 7, '{}', 6)).status, 200, 'schema six update');
assert.equal((await write(verified.idToken, 8, '{}', 7)).status, 200, 'schema seven update');
assert.equal((await write(verified.idToken, 9, '{}', 8)).status, 200, 'schema eight update');
assert.equal((await write(verified.idToken, 10, '{}', 9)).status, 403, 'future schema denied');
console.log('All 17 Firestore rules checks passed.');
