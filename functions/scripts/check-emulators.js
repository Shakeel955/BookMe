const assert = require('node:assert/strict');
const {randomUUID} = require('node:crypto');
const {initializeApp} = require('firebase-admin/app');
const {getAuth} = require('firebase-admin/auth');
const {getFirestore} = require('firebase-admin/firestore');
const {todayInPakistan} = require('../reservations');

const projectId = 'demo-bookme';
const authBase = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
const firestoreBase = 'http://127.0.0.1:8080/v1/projects/' + projectId + '/databases/(default)/documents';
const bookingFunction = 'http://127.0.0.1:5001/' + projectId + '/asia-south1/bookMe';

async function send(url, {method = 'GET', token, body} = {}) {
  const headers = {};
  if (token) headers.Authorization = 'Bearer ' + token;
  if (body) headers['Content-Type'] = 'application/json';
  const response = await fetch(url, {method, headers, body: body ? JSON.stringify(body) : undefined});
  return {http: response.status, data: await response.json()};
}

function field(value) {
  if (typeof value === 'string') return {stringValue: value};
  if (typeof value === 'boolean') return {booleanValue: value};
  if (Number.isInteger(value)) return {integerValue: String(value)};
  if (value instanceof Date) return {timestampValue: value.toISOString()};
  throw new Error('Unsupported fixture value');
}

const firestore = (path, token, options = {}) => send(firestoreBase + '/' + path, {token, ...options});
const patch = (path, token, fields, mask = '') => firestore(path + mask, token, {
  method: 'PATCH',
  body: {fields: Object.fromEntries(Object.entries(fields).map(([key, value]) => [key, field(value)]))},
});
const call = (account, action, values) => send(bookingFunction, {
  method: 'POST',
  token: account?.token,
  body: {data: {action, ...values}},
});

function expectHttp(response, status) {
  assert.equal(response.http, status, JSON.stringify(response.data));
  return response.data;
}

function shift(day, offset) {
  const date = new Date(day + 'T00:00:00Z');
  date.setUTCDate(date.getUTCDate() + offset);
  return date.toISOString().slice(0, 10);
}

async function account(name) {
  const email = name.toLowerCase() + '-' + randomUUID() + '@example.test';
  const password = randomUUID();
  const signup = expectHttp(await send(authBase + '/accounts:signUp?key=local', {
    method: 'POST', body: {email, password, returnSecureToken: true},
  }), 200);
  const uid = signup.localId;
  const token = signup.idToken;
  expectHttp(await patch('users/' + uid, token, {
    id: uid, name, email, phone: '+923001234567', university: '', avatarUrl: '',
    cnicNumber: '', studentStatus: 0, isHost: false,
  }), 200);
  return {email, password, uid, token};
}

async function main() {
  assert.match(process.env.FIREBASE_AUTH_EMULATOR_HOST || '', /^(?:127\.0\.0\.1|localhost):9099$/);
  assert.match(process.env.FIRESTORE_EMULATOR_HOST || '', /^(?:127\.0\.0\.1|localhost):8080$/);
  initializeApp({projectId});
  const store = getFirestore();
  const [host, guest, other, admin] = await Promise.all([
    account('Host'), account('Guest'), account('Other'), account('Staff'),
  ]);
  await getAuth().updateUser(admin.uid, {emailVerified: true});
  await getAuth().setCustomUserClaims(admin.uid, {admin: true});
  admin.token = expectHttp(await send(authBase + '/accounts:signInWithPassword?key=local', {
    method: 'POST', body: {email: admin.email, password: admin.password, returnSecureToken: true},
  }), 200).idToken;

  expectHttp(await patch('users/' + guest.uid, guest.token, {name: 'Updated Guest'},
    '?updateMask.fieldPaths=name'), 200);
  expectHttp(await firestore('users/' + guest.uid, other.token), 403);
  expectHttp(await patch('users/' + guest.uid, guest.token, {studentStatus: 2},
    '?updateMask.fieldPaths=studentStatus'), 403);

  const listingId = randomUUID();
  const listing = {
    listingId, name: 'Test property', type: 'Hostel', city: 'Islamabad',
    area: 'Sector F', address: '123 Test Road', description: 'Integration test fixture.',
    photos: ['https://example.test/stay.jpg'], amenities: 'Wi-Fi', houseRules: 'Quiet hours',
    rooms: [{name: 'Private room', pricePerNight: 4000, bedsAvailable: 1, guestCapacity: 2}],
  };
  expectHttp(await call(host, 'submitListing', listing), 200);
  expectHttp(await firestore('stays/' + listingId, guest.token), 403);
  expectHttp(await firestore('stays/' + listingId, host.token), 200);
  expectHttp(await call(guest, 'decideListing', {listingId, decision: 'published'}), 403);
  expectHttp(await call(admin, 'decideListing', {listingId, decision: 'published'}), 200);
  expectHttp(await firestore('stays/' + listingId, guest.token), 200);

  const savePath = 'users/' + guest.uid + '/saved/' + listingId;
  expectHttp(await send(firestoreBase + ':commit', {
    method: 'POST', token: guest.token, body: {
      writes: [{transform: {
        document: 'projects/' + projectId + '/databases/(default)/documents/' + savePath,
        fieldTransforms: [{fieldPath: 'savedAt', setToServerValue: 'REQUEST_TIME'}],
      }}],
    },
  }), 200);
  expectHttp(await firestore(savePath, guest.token), 200);
  expectHttp(await firestore(savePath, other.token), 403);
  expectHttp(await firestore(savePath, guest.token, {method: 'DELETE'}), 200);

  expectHttp(await call(guest, 'submitVerification', {
    university: 'Example University', studentEmail: 'guest@school.example.test', idNumber: 'TEST-1',
  }), 200);
  expectHttp(await call(guest, 'decideVerification', {userId: guest.uid, approve: true}), 403);
  expectHttp(await call(admin, 'decideVerification', {userId: guest.uid, approve: true}), 200);

  const today = todayInPakistan();
  const input = {
    bookingCode: 'BM-' + randomUUID(), stayId: listingId, roomId: 'room-1',
    checkIn: shift(today, 3), checkOut: shift(today, 6), guestCount: 2,
    guestName: 'Updated Guest', guestPhone: '+923001234567',
  };
  expectHttp(await call(guest, 'reserve', input), 200);
  expectHttp(await call(guest, 'reserve', input), 200);
  const receipt = expectHttp(await firestore('bookings/' + input.bookingCode, guest.token), 200);
  assert.equal(receipt.fields.totalAmount.integerValue, '11300');
  assert.equal(receipt.fields.paymentStatus.stringValue, 'dueAtProperty');
  expectHttp(await firestore('bookings/' + input.bookingCode, other.token), 403);
  expectHttp(await patch('bookings/' + input.bookingCode, guest.token, {status: 'completed'},
    '?updateMask.fieldPaths=status'), 403);
  expectHttp(await call(other, 'reserve', {...input, bookingCode: 'BM-' + randomUUID()}), 400);

  expectHttp(await call(guest, 'reschedule', {
    bookingCode: input.bookingCode, checkIn: shift(today, 5), checkOut: shift(today, 8),
  }), 200);
  expectHttp(await call(guest, 'cancel', {bookingCode: input.bookingCode}), 200);
  expectHttp(await call(guest, 'cancel', {bookingCode: input.bookingCode}), 200);

  const start = {...input, checkIn: today, checkOut: shift(today, 2)};
  const competing = await Promise.all([
    call(guest, 'reserve', {...start, bookingCode: 'BM-' + randomUUID()}),
    call(other, 'reserve', {...start, bookingCode: 'BM-' + randomUUID()}),
  ]);
  assert.deepEqual(competing.map((result) => result.http).sort(), [200, 400]);
  const winner = competing[0].http === 200 ? 0 : 1;
  const confirmed = competing[winner].data.result.bookingCode;
  expectHttp(await call(host, 'updateTripStatus', {bookingCode: confirmed, status: 'checkedIn'}), 200);
  expectHttp(await call(host, 'recordPayment', {bookingCode: confirmed}), 200);

  // Advance this reservation through checkout without changing the machine clock.
  await store.collection('bookings').doc(confirmed).update({checkOut: today});
  expectHttp(await call(host, 'updateTripStatus', {bookingCode: confirmed, status: 'completed'}), 200);
  expectHttp(await call(winner === 0 ? guest : other, 'review', {
    bookingCode: confirmed, rating: 5, comment: 'Verified emulator review.',
  }), 200);
  const reviewed = expectHttp(await firestore('stays/' + listingId, host.token), 200);
  assert.equal(reviewed.fields.reviewCount.integerValue, '1');
  console.log('Passed account, role, catalog, saved stay, student, reservation, payment, and review checks.');
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
