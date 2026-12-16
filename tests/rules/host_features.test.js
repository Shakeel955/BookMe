const {describe, it, before, after, beforeEach} = require('node:test');
const h = require('./helpers');

const {
  assertFails, assertSucceeds, as, doc, getDoc, setDoc, updateDoc, deleteDoc, writeBatch,
  serverTimestamp, Bytes, todayNumber, bookingPayload, room, stayData,
} = h;

let env;
before(async () => { env = await h.createEnv(); });
after(async () => { await env.cleanup(); });
beforeEach(async () => { await h.seed(env); });

const touch = (batch, db, uid = 'host') =>
  batch.update(doc(db, 'users', uid), {lastActionAt: serverTimestamp()});

// Mirrors ListingRepository.updateListing: one batch with the stay, the
// throttle write and any photo documents.
async function edit(db, changes, {skipTouch = false, photos = [], removed = []} = {}) {
  const batch = writeBatch(db);
  batch.update(doc(db, 'stays', 'stay1'), changes);
  if (!skipTouch) touch(batch, db);
  for (const [id, overrides] of photos) batch.set(doc(db, 'stay_photos', id), photoData(overrides));
  for (const id of removed) batch.delete(doc(db, 'stay_photos', id));
  return batch.commit();
}

function photoData(overrides = {}) {
  return {
    hostId: 'host', stayId: 'stay1', data: Bytes.fromUint8Array(new Uint8Array(1000)),
    contentType: 'image/jpeg', width: 1280, height: 720, createdAt: serverTimestamp(), ...overrides,
  };
}

describe('photos', () => {
  const withPhoto = (id) => ({photos: ['https://example.com/a.jpg', 'fs:' + id]});

  it('stores a photo together with the stay change that lists it', async () => {
    await assertSucceeds(edit(as(env, 'host'), withPhoto('p1'), {photos: [['p1', {}]]}));
  });

  it('rejects oversize, wrong type, wrong size values and extra fields', async () => {
    const db = as(env, 'host');
    const big = Bytes.fromUint8Array(new Uint8Array(200001));
    await assertFails(edit(db, withPhoto('p2'), {photos: [['p2', {data: big}]]}));
    await assertFails(edit(db, withPhoto('p3'), {photos: [['p3', {contentType: 'image/png'}]]}));
    await assertFails(edit(db, withPhoto('p4'), {photos: [['p4', {width: 1281}]]}));
    await assertFails(edit(db, withPhoto('p5'), {photos: [['p5', {extra: true}]]}));
    await assertFails(edit(db, withPhoto('p6'), {photos: [['p6', {data: 'text'}]]}));
  });

  it('accepts a photo at exactly 200000 bytes', async () => {
    const exact = Bytes.fromUint8Array(new Uint8Array(200000));
    await assertSucceeds(edit(as(env, 'host'), withPhoto('p7'), {photos: [['p7', {data: exact}]]}));
  });

  it('rejects a photo that the stay does not list, or listed for another host', async () => {
    const db = as(env, 'host');
    await assertFails(edit(db, {description: 'Quiet'}, {photos: [['p8', {}]]}));
    await env.withSecurityRulesDisabled((context) =>
      setDoc(doc(context.firestore(), 'users', 'guest2'), h.userData('guest2', {isHost: true})));
    const other = as(env, 'guest2');
    const batch = writeBatch(other);
    batch.set(doc(other, 'stay_photos', 'p9'), photoData({hostId: 'guest2'}));
    await assertFails(batch.commit());
    await assertFails(setDoc(doc(db, 'stay_photos', 'p10'), photoData()));
  });

  it('rejects an unverified email and a ninth photo', async () => {
    const unverified = env.authenticatedContext('host', {email: 'host@example.test', email_verified: false}).firestore();
    await assertFails(edit(unverified, withPhoto('p11'), {photos: [['p11', {}]]}));
    const nine = Array.from({length: 9}, (_, i) => 'fs:q' + i);
    await assertFails(edit(as(env, 'host'), {photos: nine},
      {photos: nine.map((entry) => [entry.slice(3), {}])}));
  });

  it('lets a host keep eight photos', async () => {
    const eight = Array.from({length: 8}, (_, i) => 'fs:r' + i);
    await assertSucceeds(edit(as(env, 'host'), {photos: eight},
      {photos: eight.map((entry) => [entry.slice(3), {}])}));
  });

  describe('reading', () => {
    beforeEach(async () => {
      await env.withSecurityRulesDisabled(async (context) => {
        const db = context.firestore();
        await setDoc(doc(db, 'stay_photos', 'rp'), photoData());
        await setDoc(doc(db, 'stays', 'draft'), stayData({id: 'draft', approval: 'pending'}));
        await setDoc(doc(db, 'stay_photos', 'dp'), photoData({stayId: 'draft'}));
      });
    });

    it('shows photos of a published stay to anyone', async () => {
      await assertSucceeds(getDoc(doc(as(env, 'guest'), 'stay_photos', 'rp')));
      await assertSucceeds(getDoc(doc(env.unauthenticatedContext().firestore(), 'stay_photos', 'rp')));
    });

    it('shows photos of an unpublished stay only to its host and admins', async () => {
      await assertFails(getDoc(doc(as(env, 'guest'), 'stay_photos', 'dp')));
      await assertSucceeds(getDoc(doc(as(env, 'host'), 'stay_photos', 'dp')));
      await assertSucceeds(getDoc(doc(as(env, 'admin'), 'stay_photos', 'dp')));
    });

    it('rejects listing every photo', async () => {
      await assertFails(h.getDocs(h.collection(as(env, 'guest'), 'stay_photos')));
      await assertSucceeds(h.getDocs(h.query(
        h.collection(as(env, 'host'), 'stay_photos'), h.where('hostId', '==', 'host'))));
    });

    it('deletes only when the stay no longer lists the photo', async () => {
      const db = as(env, 'host');
      await env.withSecurityRulesDisabled((context) =>
        updateDoc(doc(context.firestore(), 'stays', 'stay1'), {photos: ['https://example.com/a.jpg', 'fs:rp']}));
      await assertFails(deleteDoc(doc(db, 'stay_photos', 'rp')));
      await assertFails(deleteDoc(doc(as(env, 'guest'), 'stay_photos', 'rp')));
      await assertSucceeds(edit(db, {photos: ['https://example.com/a.jpg']}, {removed: ['rp']}));
    });

    it('deletes a photo when the listing is archived', async () => {
      await env.withSecurityRulesDisabled((context) =>
        updateDoc(doc(context.firestore(), 'stays', 'stay1'), {photos: ['https://example.com/a.jpg', 'fs:rp']}));
      const db = as(env, 'host');
      const batch = writeBatch(db);
      batch.update(doc(db, 'stays', 'stay1'), {approval: 'archived'});
      batch.delete(doc(db, 'stay_photos', 'rp'));
      await assertSucceeds(batch.commit());
    });
  });
});

describe('editing a listing', () => {
  it('lets the host change description, amenities, rules and prices without a new review', async () => {
    const db = as(env, 'host');
    await assertSucceeds(edit(db, {description: 'Updated', amenities: ['Wi-Fi'], houseRules: ['Quiet']}));
    await assertSucceeds(edit(db, {rooms: [room({pricePerNight: 5000})], startingPricePerNight: 5000},
      {skipTouch: true}));
    const stay = (await getDoc(doc(db, 'stays', 'stay1'))).data();
    if (stay.approval !== 'published') throw new Error('approval changed to ' + stay.approval);
  });

  it('requires the throttle write', async () => {
    await assertFails(edit(as(env, 'host'), {description: 'x'}, {skipTouch: true}));
  });

  it('sends the listing back to review when name, type or address change', async () => {
    const db = as(env, 'host');
    for (const changes of [{name: 'New name'}, {type: 'Hotel'}, {address: '2 Side St'}]) {
      await assertFails(edit(db, changes));
      await env.withSecurityRulesDisabled((context) =>
        updateDoc(doc(context.firestore(), 'users', 'host'), {lastActionAt: new Date(Date.now() - 3600000)}));
      await assertSucceeds(edit(db, {...changes, approval: 'pending'}));
      await env.withSecurityRulesDisabled((context) => Promise.all([
        updateDoc(doc(context.firestore(), 'stays', 'stay1'), {approval: 'published'}),
        updateDoc(doc(context.firestore(), 'users', 'host'), {lastActionAt: new Date(Date.now() - 3600000)}),
      ]));
    }
  });

  it('requires review for an added room and keeps existing rooms in place', async () => {
    const db = as(env, 'host');
    const added = [room(), room({id: 'room-2', name: 'Dorm', pricePerNight: 6000})];
    await assertFails(edit(db, {rooms: added}));
    await assertSucceeds(edit(db, {rooms: added, approval: 'pending'}));
  });

  it('rejects fewer beds, a changed room id, a dropped room and a wrong starting price', async () => {
    const db = as(env, 'host');
    await assertFails(edit(db, {rooms: [room({bedsAvailable: 1})]}));
    await assertFails(edit(db, {rooms: [room({id: 'other'})]}));
    await assertFails(edit(db, {rooms: []}));
    await assertFails(edit(db, {rooms: [room({pricePerNight: 5000})], startingPricePerNight: 4500}));
    await assertFails(edit(db, {rooms: [room({pricePerNight: 4500.5})]}));
    await assertSucceeds(edit(db, {rooms: [room({bedsAvailable: 5})]}));
  });

  it('rejects a cheaper later room (rooms[0] must be the cheapest)', async () => {
    await assertFails(edit(as(env, 'host'), {
      rooms: [room(), room({id: 'room-2', pricePerNight: 100})], approval: 'pending',
    }));
  });

  it('rejects touching fields a host must not change', async () => {
    const db = as(env, 'host');
    await assertFails(edit(db, {hostId: 'guest'}));
    await assertFails(edit(db, {rating: 5}));
    await assertFails(edit(db, {reviews: [{id: 'x'}]}));
    await assertFails(edit(db, {approval: 'published', description: 'x', createdAt: new Date()}));
    await assertFails(edit(db, {description: ''}));
    await assertFails(edit(db, {photos: ['http://example.com/a.jpg']}));
  });

  it('rejects other users, archived listings and an unverified email', async () => {
    await assertFails(edit(as(env, 'guest'), {description: 'x'}));
    const unverified = env.authenticatedContext('host', {email: 'host@example.test', email_verified: false}).firestore();
    await assertFails(edit(unverified, {description: 'x'}));
    await env.withSecurityRulesDisabled((context) =>
      updateDoc(doc(context.firestore(), 'stays', 'stay1'), {approval: 'archived'}));
    await assertFails(edit(as(env, 'host'), {description: 'x'}));
  });

  it('lets a rejected listing be edited and resubmitted', async () => {
    await env.withSecurityRulesDisabled((context) =>
      updateDoc(doc(context.firestore(), 'stays', 'stay1'), {approval: 'rejected'}));
    await assertSucceeds(edit(as(env, 'host'), {description: 'Fixed', approval: 'pending'}));
  });

  it('fits ten rooms and eight photos inside the rules budget', async () => {
    const rooms = Array.from({length: 10}, (_, i) => room({id: 'room-' + i, pricePerNight: 4500 + i}));
    const photos = Array.from({length: 8}, (_, i) => 'https://example.com/' + i + '.jpg');
    await env.withSecurityRulesDisabled((context) =>
      updateDoc(doc(context.firestore(), 'stays', 'stay1'), {rooms, photos}));
    const db = as(env, 'host');
    await assertSucceeds(edit(db, {description: 'Big listing', photos: [...photos.slice(1), photos[0]]}));
    await assertSucceeds(edit(db, {rooms: rooms.map((r) => ({...r, bedsAvailable: r.bedsAvailable + 1}))},
      {skipTouch: true}));
  });
});

describe('blocking dates', () => {
  const start = () => todayNumber() + 10;

  async function block(db, from, nights, blocked, {room = 0, tamper = {}} = {}) {
    const available = await h.readAvailability(db, 'stay1', room);
    return setDoc(doc(db, 'availability', 'stay1_' + room), {
      stayId: 'stay1', roomIndex: room, booked: available.booked ?? {}, blocked,
      ...(available.lastBooking ? {lastBooking: available.lastBooking} : {}),
      updatedAt: serverTimestamp(), blockFrom: from, blockNights: nights, ...tamper,
    });
  }
  const days = (from, nights, units) => Object.fromEntries(
    Array.from({length: nights}, (_, i) => [String(from + i), units]));

  it('lets the host block and unblock a range', async () => {
    const db = as(env, 'host');
    await assertSucceeds(block(db, start(), 3, days(start(), 3, 2)));
    await assertSucceeds(block(db, start() + 1, 1, days(start(), 1, 2) + {} && {
      [String(start())]: 2, [String(start() + 2)]: 2,
    }));
    await assertSucceeds(block(db, start(), 3, {}));
  });

  it('rejects anyone but the host of the stay', async () => {
    await assertFails(block(as(env, 'guest'), start(), 2, days(start(), 2, 1)));
    await assertFails(block(as(env, 'admin'), start(), 2, days(start(), 2, 1)));
  });

  it('rejects past days, more than 14 nights and more than a year ahead', async () => {
    const db = as(env, 'host');
    await assertFails(block(db, todayNumber() - 1, 2, days(todayNumber() - 1, 2, 1)));
    await assertFails(block(db, start(), 15, days(start(), 15, 1)));
    await assertSucceeds(block(db, start(), 14, days(start(), 14, 1)));
    await assertFails(block(db, todayNumber() + 400, 1, days(todayNumber() + 400, 1, 1)));
  });

  it('rejects more units than the room has beds', async () => {
    await assertFails(block(as(env, 'host'), start(), 1, days(start(), 1, 3)));
    await assertFails(block(as(env, 'host'), start(), 1, days(start(), 1, -1)));
  });

  it('rejects blocking beds that are already booked', async () => {
    await assertSucceeds(h.reserve(as(env, 'guest'), 'BM-K1', 'guest', {checkInDay: start(), nights: 1}));
    await assertFails(block(as(env, 'host'), start(), 1, days(start(), 1, 2)));
    await assertSucceeds(block(as(env, 'host'), start(), 1, days(start(), 1, 1)));
  });

  it('rejects changes outside the declared range and changes to booked', async () => {
    const db = as(env, 'host');
    await assertFails(block(db, start(), 2, days(start(), 4, 1)));
    await assertFails(block(db, start(), 2, days(start(), 2, 1), {tamper: {booked: {[String(start())]: 1}}}));
    await assertFails(block(db, start(), 2, days(start(), 2, 1), {tamper: {extra: 1}}));
    await assertFails(block(db, start(), 2, days(start(), 2, 1), {room: 5}));
  });

  it('stops a reservation on a fully blocked night and allows it on a free one', async () => {
    await assertSucceeds(block(as(env, 'host'), start(), 1, days(start(), 1, 2)));
    await assertFails(h.reserve(as(env, 'guest'), 'BM-K2', 'guest', {checkInDay: start(), nights: 1}));
    await assertSucceeds(h.reserve(as(env, 'guest'), 'BM-K3', 'guest', {checkInDay: start() + 1, nights: 1}));
  });

  it('keeps blocks when bookings change the same document', async () => {
    await assertSucceeds(block(as(env, 'host'), start() + 4, 1, days(start() + 4, 1, 1)));
    await assertSucceeds(h.reserve(as(env, 'guest'), 'BM-K4', 'guest', {checkInDay: start(), nights: 1}));
    await assertSucceeds(block(as(env, 'host'), start() + 4, 1, {}));
  });
});
