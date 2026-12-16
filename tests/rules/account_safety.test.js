const {describe, it, before, after, beforeEach} = require('node:test');
const h = require('./helpers');

const {
  assertFails, assertSucceeds, as, doc, getDoc, setDoc, updateDoc, deleteDoc, writeBatch,
  serverTimestamp, increment, todayNumber, bookingPayload,
} = h;

let env;
before(async () => { env = await h.createEnv(); });
after(async () => { await env.cleanup(); });
beforeEach(async () => { await h.seed(env); });

const soon = (offset = 5) => todayNumber() + offset;
const longAgo = () => new Date(Date.now() - 3600 * 1000);

async function plant(code, overrides = {}, {counted = true} = {}) {
  await env.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    const payload = {...bookingPayload(code, 'guest', overrides), bookingDate: new Date(), updatedAt: new Date()};
    await setDoc(doc(db, 'bookings', code), payload);
    await setDoc(doc(db, 'availability', 'stay1_' + payload.roomIndex), {
      stayId: 'stay1', roomIndex: payload.roomIndex, blocked: {}, lastBooking: code,
      booked: h.bookedDelta({}, h.range(payload.checkInDay, payload.nights), 1),
    });
    if (counted) await updateDoc(doc(db, 'users', 'guest'), {activeBookings: 1});
  });
}

async function settle(uid = 'guest', fields = {}) {
  await env.withSecurityRulesDisabled((context) =>
    updateDoc(doc(context.firestore(), 'users', uid), {lastActionAt: longAgo(), ...fields}));
}

const release = (db, code, uid = 'guest') =>
  [doc(db, 'users', uid), {activeBookings: increment(-1), releasedBooking: code}];

describe('open booking limit', () => {
  it('allows five open bookings and rejects the sixth', async () => {
    const db = as(env, 'guest');
    for (let index = 0; index < 5; index++) {
      await settle();
      await assertSucceeds(h.reserve(db, 'BM-L' + index, 'guest', {checkInDay: soon(5 + index * 3), nights: 1}));
    }
    await settle();
    await assertFails(h.reserve(db, 'BM-L5', 'guest', {checkInDay: soon(40), nights: 1}));
  });

  it('rejects a reservation that does not add one to the counter', async () => {
    await assertFails(h.reserve(as(env, 'guest'), 'BM-N1', 'guest', {
      checkInDay: soon(), nights: 1, tamper: {userUpdate: {lastActionAt: serverTimestamp()}},
    }));
    await assertFails(h.reserve(as(env, 'guest'), 'BM-N2', 'guest', {
      checkInDay: soon(), nights: 1,
      tamper: {userUpdate: {lastActionAt: serverTimestamp(), activeBookings: increment(2)}},
    }));
  });

  it('rejects a user raising or lowering the counter by hand', async () => {
    const db = as(env, 'guest');
    await assertFails(updateDoc(doc(db, 'users', 'guest'), {activeBookings: 3}));
    await assertFails(updateDoc(doc(db, 'users', 'guest'), {activeBookings: increment(-1)}));
  });

  it('gives the slot back when the guest cancels', async () => {
    await plant('BM-C1', {checkInDay: soon(), nights: 1});
    const db = as(env, 'guest');
    await assertSucceeds(h.cancelBooking(db, 'BM-C1'));
    const profile = (await getDoc(doc(db, 'users', 'guest'))).data();
    if (profile.activeBookings !== 0) throw new Error('counter is ' + profile.activeBookings);
  });

  it('gives the slot back when the host cancels', async () => {
    await plant('BM-C2', {checkInDay: soon(), nights: 1});
    await assertSucceeds(cancelAsHost('BM-C2'));
  });

  async function cancelAsHost(code) {
    const host = as(env, 'host');
    const booking = (await getDoc(doc(host, 'bookings', code))).data();
    const available = await h.readAvailability(host, 'stay1', 0);
    const batch = writeBatch(host);
    batch.update(doc(host, 'bookings', code), {
      status: 'cancelled', paymentStatus: 'cancelled', updatedAt: serverTimestamp(), cancelReason: 'Closed',
    });
    batch.set(doc(host, 'availability', 'stay1_0'), {
      stayId: 'stay1', roomIndex: 0, blocked: {}, lastBooking: code, updatedAt: serverTimestamp(),
      booked: h.bookedDelta(available.booked, h.range(booking.checkInDay, booking.nights), -1),
    });
    batch.update(...release(host, code));
    return batch.commit();
  }

  it('gives the slot back on no-show and on completion', async () => {
    await plant('BM-S1', {checkInDay: todayNumber() - 1, nights: 3});
    const host = as(env, 'host');
    const batch = writeBatch(host);
    batch.update(doc(host, 'bookings', 'BM-S1'), {status: 'noShow', updatedAt: serverTimestamp()});
    batch.set(doc(host, 'availability', 'stay1_0'), {
      stayId: 'stay1', roomIndex: 0, blocked: {}, lastBooking: 'BM-S1', updatedAt: serverTimestamp(),
      booked: {[String(todayNumber() - 1)]: 1},
    });
    batch.update(...release(host, 'BM-S1'));
    await assertSucceeds(batch.commit());

    await h.seed(env);
    await plant('BM-S2', {
      checkInDay: todayNumber() - 3, nights: 2,
      booking: {status: 'checkedIn', paymentStatus: 'paidAtProperty'},
    });
    const done = writeBatch(host);
    done.update(doc(host, 'bookings', 'BM-S2'), {status: 'completed'});
    done.update(...release(host, 'BM-S2'));
    await assertSucceeds(done.commit());
  });

  it('rejects a release without a matching booking change', async () => {
    await plant('BM-X1', {checkInDay: soon(), nights: 1});
    const db = as(env, 'guest');
    await assertFails(updateDoc(...release(db, 'BM-X1')));
    await assertFails(updateDoc(...release(as(env, 'guest2'), 'BM-X1')));
    await assertFails(updateDoc(...release(as(env, 'host'), 'BM-X1')));
  });

  it('rejects releasing the same booking twice', async () => {
    await plant('BM-X2', {checkInDay: soon(), nights: 1});
    const db = as(env, 'guest');
    await assertSucceeds(h.cancelBooking(db, 'BM-X2'));
    await assertFails(updateDoc(...release(db, 'BM-X2')));
  });

  it('rejects releasing below zero', async () => {
    await plant('BM-X3', {checkInDay: soon(), nights: 1}, {counted: false});
    await assertFails(h.cancelBooking(as(env, 'guest'), 'BM-X3'));
  });
});

describe('blocked users', () => {
  const block = (db, uid, extra = {}) => setDoc(doc(db, 'blocked_users', uid), {
    blockedBy: 'admin', blockedAt: serverTimestamp(), ...extra,
  });

  it('lets an admin block and unblock, and nobody else', async () => {
    await assertSucceeds(block(as(env, 'admin'), 'guest', {reason: 'Spam'}));
    await assertFails(block(as(env, 'host'), 'guest2'));
    await assertFails(block(as(env, 'guest'), 'guest2', {blockedBy: 'guest'}));
    await assertFails(block(as(env, 'admin'), 'admin'));
    await assertFails(block(as(env, 'admin'), 'guest2', {extra: 1}));
    await assertFails(deleteDoc(doc(as(env, 'guest'), 'blocked_users', 'guest')));
    await assertSucceeds(deleteDoc(doc(as(env, 'admin'), 'blocked_users', 'guest')));
  });

  it('lets a user see only their own block', async () => {
    await env.withSecurityRulesDisabled((context) => block(context.firestore(), 'guest'));
    await assertSucceeds(getDoc(doc(as(env, 'guest'), 'blocked_users', 'guest')));
    await assertFails(getDoc(doc(as(env, 'guest2'), 'blocked_users', 'guest')));
    await assertSucceeds(getDoc(doc(as(env, 'admin'), 'blocked_users', 'guest')));
  });

  it('stops a blocked user reserving, listing, saving, reviewing and editing', async () => {
    await plant('BM-B1', {checkInDay: todayNumber() - 5, nights: 2, booking: {status: 'completed'}}, {counted: false});
    await env.withSecurityRulesDisabled((context) => block(context.firestore(), 'guest'));
    const db = as(env, 'guest');
    await assertFails(h.reserve(db, 'BM-B2', 'guest', {checkInDay: soon(), nights: 1}));
    await assertFails(setDoc(doc(db, 'stays', 'S9'), {id: 'S9'}));
    await assertFails(setDoc(doc(db, 'users', 'guest', 'saved', 'stay1'), {savedAt: serverTimestamp()}));
    await assertFails(updateDoc(doc(db, 'users', 'guest'), {name: 'New name'}));
    await assertFails(setDoc(doc(db, 'stays', 'stay1', 'reviews', 'BM-B1'), {
      id: 'BM-B1', userId: 'guest', userName: 'Guest', rating: 5, comment: 'Nice',
      date: '2026-01-01', hidden: false,
    }));
  });

  it('still lets a blocked user cancel and delete their account data', async () => {
    await plant('BM-B3', {checkInDay: soon(), nights: 1});
    await env.withSecurityRulesDisabled((context) => block(context.firestore(), 'guest'));
    await assertSucceeds(h.cancelBooking(as(env, 'guest'), 'BM-B3'));
    await assertSucceeds(deleteDoc(doc(as(env, 'guest'), 'users', 'guest')));
  });

  it('allows reserving again after the block is removed', async () => {
    await env.withSecurityRulesDisabled(async (context) => {
      await block(context.firestore(), 'guest');
      await deleteDoc(doc(context.firestore(), 'blocked_users', 'guest'));
    });
    await assertSucceeds(h.reserve(as(env, 'guest'), 'BM-B4', 'guest', {checkInDay: soon(), nights: 1}));
  });
});

describe('account deletion', () => {
  it('lets a host archive their own listing and nothing else on it', async () => {
    const host = as(env, 'host');
    await assertFails(updateDoc(doc(host, 'stays', 'stay1'), {approval: 'archived', name: 'Renamed'}));
    await assertFails(updateDoc(doc(as(env, 'guest'), 'stays', 'stay1'), {approval: 'archived'}));
    await env.withSecurityRulesDisabled((context) =>
      updateDoc(doc(context.firestore(), 'stays', 'stay1'), {approval: 'pending'}));
    await assertFails(updateDoc(doc(host, 'stays', 'stay1'), {approval: 'published'}));
    await assertSucceeds(updateDoc(doc(host, 'stays', 'stay1'), {approval: 'archived'}));
    await assertFails(updateDoc(doc(host, 'stays', 'stay1'), {approval: 'published'}));
  });

  it('lets a guest anonymise their own bookings only', async () => {
    await plant('BM-D1', {checkInDay: todayNumber() - 5, nights: 2, booking: {status: 'completed'}}, {counted: false});
    const anonymise = {guestName: 'Deleted user', guestPhone: ''};
    await assertFails(updateDoc(doc(as(env, 'guest2'), 'bookings', 'BM-D1'), anonymise));
    await assertFails(updateDoc(doc(as(env, 'guest'), 'bookings', 'BM-D1'), {guestName: 'Someone', guestPhone: ''}));
    await assertFails(updateDoc(doc(as(env, 'guest'), 'bookings', 'BM-D1'), {...anonymise, totalAmount: 1}));
    await assertSucceeds(updateDoc(doc(as(env, 'guest'), 'bookings', 'BM-D1'), anonymise));
  });

  it('lets a user delete their own saved list, notifications, verification and profile', async () => {
    const guest = as(env, 'guest');
    await env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, 'users', 'guest', 'saved', 'stay1'), {savedAt: new Date()});
      await setDoc(doc(db, 'users', 'guest', 'notifications', 'n1'), {
        title: 't', message: 'm', read: false, createdAt: new Date(), ref: {type: 'stay', id: 'stay1'},
      });
      await setDoc(doc(db, 'student_verifications', 'guest'), {status: 'pending'});
    });
    await assertSucceeds(deleteDoc(doc(guest, 'users', 'guest', 'saved', 'stay1')));
    await assertSucceeds(deleteDoc(doc(guest, 'users', 'guest', 'notifications', 'n1')));
    await assertSucceeds(deleteDoc(doc(guest, 'student_verifications', 'guest')));
    await assertSucceeds(deleteDoc(doc(guest, 'users', 'guest')));
  });

  it('rejects deleting somebody else\'s data', async () => {
    const other = as(env, 'guest2');
    await env.withSecurityRulesDisabled((context) =>
      setDoc(doc(context.firestore(), 'student_verifications', 'guest'), {status: 'pending'}));
    await assertFails(deleteDoc(doc(other, 'users', 'guest')));
    await assertFails(deleteDoc(doc(other, 'student_verifications', 'guest')));
    await assertFails(deleteDoc(doc(as(env, 'admin'), 'users', 'guest')));
    await assertFails(deleteDoc(doc(as(env, 'admin'), 'users', 'admin')));
  });
});
