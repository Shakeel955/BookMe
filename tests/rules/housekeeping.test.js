const {describe, it, before, after, beforeEach} = require('node:test');
const h = require('./helpers');

const {
  assertFails, assertSucceeds, as, doc, getDoc, setDoc, writeBatch, serverTimestamp, todayNumber,
  bookingPayload,
} = h;

let env;
before(async () => { env = await h.createEnv(); });
after(async () => { await env.cleanup(); });
beforeEach(async () => { await h.seed(env); });

const t = () => todayNumber();
const key = (day) => String(day);

async function plantAvailability(booked, blocked = {}) {
  await env.withSecurityRulesDisabled((context) =>
    setDoc(doc(context.firestore(), 'availability', 'stay1_0'), {
      stayId: 'stay1', roomIndex: 0, booked, blocked, lastBooking: 'BM-old', updatedAt: new Date(),
    }));
}

async function prune(db, from, count, booked, blocked = {}, extra = {}) {
  const current = (await getDoc(doc(db, 'availability', 'stay1_0')).catch(() => null))?.data();
  return setDoc(doc(db, 'availability', 'stay1_0'), {
    stayId: 'stay1', roomIndex: 0, booked, blocked, lastBooking: current?.lastBooking ?? 'BM-old', updatedAt: serverTimestamp(),
    pruneFrom: from, pruneNights: count, ...extra,
  });
}

describe('pruning past days from availability', () => {
  const booked = () => ({[key(t() - 5)]: 1, [key(t() - 4)]: 2, [key(t() - 3)]: 1, [key(t() + 2)]: 1});

  it('lets anyone signed in delete past keys', async () => {
    await plantAvailability(booked(), {[key(t() - 4)]: 1, [key(t() + 3)]: 1});
    await assertSucceeds(prune(as(env, 'guest2'), t() - 5, 3, {[key(t() + 2)]: 1}, {[key(t() + 3)]: 1}));
    const after = (await getDoc(doc(as(env, 'guest'), 'availability', 'stay1_0'))).data();
    if (Object.keys(after.booked).length !== 1 || Object.keys(after.blocked).length !== 1) {
      throw new Error('unexpected result ' + JSON.stringify(after));
    }
  });

  it('rejects anonymous users and a missing document', async () => {
    await plantAvailability(booked());
    await assertFails(prune(env.unauthenticatedContext().firestore(), t() - 5, 3, {[key(t() + 2)]: 1}));
    await env.clearFirestore();
    await assertFails(prune(as(env, 'guest'), t() - 5, 3, {}));
  });

  it('rejects removing today or a future day', async () => {
    await plantAvailability({...booked(), [key(t())]: 1});
    await assertFails(prune(as(env, 'guest'), t() - 1, 2, {...booked()}));
    await assertFails(prune(as(env, 'guest'), t() + 2, 1, {[key(t() - 5)]: 1, [key(t() - 4)]: 2, [key(t() - 3)]: 1}));
  });

  it('rejects changing, adding or removing anything outside the range', async () => {
    await plantAvailability(booked());
    const db = as(env, 'guest');
    // a future key changed
    await assertFails(prune(db, t() - 5, 3, {[key(t() + 2)]: 2}));
    // a past key outside the declared range removed
    await assertFails(prune(db, t() - 5, 2, {[key(t() + 2)]: 1}));
    // a new key added
    await assertFails(prune(db, t() - 5, 3, {[key(t() + 2)]: 1, [key(t() + 9)]: 1}));
    // a past key inside the range changed instead of removed
    await assertFails(prune(db, t() - 5, 3, {[key(t() - 4)]: 1, [key(t() + 2)]: 1}));
  });

  it('rejects more than 14 days, odd values and a changed lastBooking', async () => {
    await plantAvailability(booked());
    const db = as(env, 'guest');
    await assertFails(prune(db, t() - 20, 15, {[key(t() + 2)]: 1}));
    await assertFails(prune(db, t() - 5, 0, booked()));
    await assertFails(prune(db, 'x', 3, {[key(t() + 2)]: 1}));
    await assertFails(prune(db, t() - 5, 3, {[key(t() + 2)]: 1}, {}, {lastBooking: 'BM-other'}));
    await assertFails(prune(db, t() - 5, 3, {[key(t() + 2)]: 1}, {}, {stayId: 'stay2'}));
  });

  it('removes 14 days at once', async () => {
    const old = Object.fromEntries(Array.from({length: 14}, (_, i) => [key(t() - 20 + i), 1]));
    await plantAvailability({...old, [key(t() + 1)]: 1});
    await assertSucceeds(prune(as(env, 'guest'), t() - 20, 14, {[key(t() + 1)]: 1}));
  });
});

describe('releasing nights that are still ahead', () => {
  async function plantBooking(code, checkInDay, nights, booking = {}) {
    await env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, 'bookings', code), {
        ...bookingPayload(code, 'guest', {checkInDay, nights, booking}), bookingDate: new Date(), updatedAt: new Date(),
      });
      await setDoc(doc(db, 'availability', 'stay1_0'), {
        stayId: 'stay1', roomIndex: 0, blocked: {}, lastBooking: code,
        booked: h.bookedDelta({}, h.range(checkInDay, nights), 1),
      });
    });
  }

  const noShow = (db, code, booked) => {
    const batch = writeBatch(db);
    batch.update(doc(db, 'bookings', code), {status: 'noShow', updatedAt: serverTimestamp()});
    batch.set(doc(db, 'availability', 'stay1_0'), {
      stayId: 'stay1', roomIndex: 0, booked, blocked: {}, lastBooking: code, updatedAt: serverTimestamp(),
    });
    return batch.commit();
  };

  it('marks a booking that ended days ago as a no-show without touching any night', async () => {
    await plantBooking('BM-E1', t() - 6, 2);
    const same = h.bookedDelta({}, h.range(t() - 6, 2), 1);
    await assertFails(noShow(as(env, 'host'), 'BM-E1', {}));
    await assertSucceeds(noShow(as(env, 'host'), 'BM-E1', same));
  });

  it('works after the past nights have been pruned', async () => {
    await plantBooking('BM-E2', t() - 1, 3);
    await assertSucceeds(prune(as(env, 'guest2'), t() - 1, 1, {[key(t())]: 1, [key(t() + 1)]: 1}));
    await assertSucceeds(noShow(as(env, 'host'), 'BM-E2', {}));
  });

  it('lets the host cancel a booking in progress and release only the nights ahead', async () => {
    await plantBooking('BM-E3', t() - 1, 3);
    const host = as(env, 'host');
    const batch = writeBatch(host);
    batch.update(doc(host, 'bookings', 'BM-E3'), {
      status: 'cancelled', paymentStatus: 'cancelled', cancelReason: 'Maintenance', updatedAt: serverTimestamp(),
    });
    batch.set(doc(host, 'availability', 'stay1_0'), {
      stayId: 'stay1', roomIndex: 0, booked: {[key(t() - 1)]: 1}, blocked: {}, lastBooking: 'BM-E3',
      updatedAt: serverTimestamp(),
    });
    await assertSucceeds(batch.commit());
  });
});
