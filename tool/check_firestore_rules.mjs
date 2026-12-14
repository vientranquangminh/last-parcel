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
function dayKey(offsetDays) {
  return new Date(Date.now() + offsetDays * 86400000).toISOString().slice(0, 10);
}

async function score(token, owner, value, { day = dayKey(0), name = 'Rider', extra = {} } = {}) {
  return post(`${documents}:commit`, {
    writes: [{
      update: {
        name: `${database}/documents/daily/${day}/scores/${owner}`,
        fields: {
          score: { integerValue: String(value) },
          name: { stringValue: name },
          ...extra,
        },
      },
      updateTransforms: [{ fieldPath: 'updatedAt', setToServerValue: 'REQUEST_TIME' }],
    }],
  }, token);
}

const otherUid = otherVerified.localId;
assert.equal((await score(unverified.idToken, uid, 100)).status, 403, 'unverified score');
assert.equal((await score(verified.idToken, otherUid, 100)).status, 403, 'score for another uid');
assert.equal((await score(verified.idToken, uid, 100, { day: dayKey(-3) })).status, 403, 'closed day');
assert.equal((await score(verified.idToken, uid, 100, { day: 'not-a-day' })).status, 403, 'malformed day');
assert.equal((await score(verified.idToken, uid, 0)).status, 403, 'zero score');
assert.equal((await score(verified.idToken, uid, 100, { name: 'x'.repeat(21) })).status, 403, 'long name');
assert.equal((await score(verified.idToken, uid, 100, { extra: { coins: { integerValue: '9' } } })).status, 403, 'extra field');
assert.equal((await score(verified.idToken, uid, 100)).status, 200, 'score create');
assert.equal((await score(verified.idToken, uid, 100, { name: 'Renamed' })).status, 200, 'rename at same score');
assert.equal((await score(verified.idToken, uid, 90)).status, 403, 'lower score');
assert.equal((await score(verified.idToken, uid, 140)).status, 200, 'higher score');
assert.equal((await score(verified.idToken, uid, 150, { day: dayKey(-1) })).status, 200, 'yesterday still open');
assert.equal((await score(otherVerified.idToken, otherUid, 120)).status, 200, 'second player');
const board = await fetch(`${documents}/daily/${dayKey(0)}/scores`);
assert.equal(board.status, 200, 'public board read');
assert.equal((await board.json()).documents.length, 2, 'board entries');
console.log('All 32 Firestore rules checks passed.');
