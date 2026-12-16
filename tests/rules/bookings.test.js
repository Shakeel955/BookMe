const {describe, it, before, after, beforeEach} = require('node:test');
const h = require('./helpers');

const {
  assertFails, assertSucceeds, as, doc, getDoc, setDoc, updateDoc, writeBatch, serverTimestamp,
  todayNumber, range, bookedDelta, bookingPayload,
} = h;

let env;
before(async () => { env = await h.createEnv(); });
after(async () => { await env.cleanup(); });
beforeEach(async () => { await h.seed(env); });

const soon = () => todayNumber() + 5;

// Plants a booking (and its availability) without going through the rules.
async function plant(code, overrides = {}, availabilityBooked) {
  await env.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    const payload = {...bookingPayload(code, 'guest', overrides), bookingDate: new Date(), updatedAt: new Date()};
    await setDoc(doc(db, 'bookings', code), payload);
    if (payload.status === 'confirmed' || payload.status === 'checkedIn') {
      await updateDoc(doc(db, 'users', 'guest'), {activeBookings: 1});
    }
    await setDoc(doc(db, 'availability', 'stay1_' + payload.roomIndex), {
      stayId: 'stay1', roomIndex: payload.roomIndex, blocked: {}, lastBooking: code,
      booked: availabilityBooked ?? bookedDelta({}, range(payload.checkInDay, payload.nights), 1),
    });
  });
}

describe('reserve', () => {
  it('accepts a correct reservation and counts each night', async () => {
    const db = as(env, 'guest');
    await assertSucceeds(h.reserve(db, 'BM-1', 'guest', {checkInDay: soon(), nights: 2}));
    const availability = await h.readAvailability(db, 'stay1', 0);
    await assertSucceeds(getDoc(doc(db, 'bookings', 'BM-1')));
    if (availability.booked[String(soon())] !== 1 || availability.booked[String(soon() + 1)] !== 1) {
      throw new Error('nights were not counted: ' + JSON.stringify(availability.booked));
    }
  });

  it('accepts the 14-night maximum', async () => {
    await assertSucceeds(h.reserve(as(env, 'guest'), 'BM-14', 'guest', {checkInDay: soon(), nights: 14}));
  });

  it('rejects more than 14 nights', async () => {
    await assertFails(h.reserve(as(env, 'guest'), 'BM-15', 'guest', {checkInDay: soon(), nights: 15}));
  });

  it('rejects a student discount for an unverified student', async () => {
    const subtotal = 4500 * 3;
    await assertFails(h.reserve(as(env, 'guest'), 'BM-2', 'guest', {
      checkInDay: soon(), nights: 3,
      booking: {studentDiscount: 1350, totalAmount: subtotal + 500 - 1350},
    }));
  });

  it('accepts the 10% student discount for a verified student on 3+ nights', async () => {
    await env.withSecurityRulesDisabled((context) =>
      updateDoc(doc(context.firestore(), 'users', 'guest'), {studentStatus: 2}));
    const subtotal = 4500 * 3;
    await assertSucceeds(h.reserve(as(env, 'guest'), 'BM-3', 'guest', {
      checkInDay: soon(), nights: 3,
      booking: {studentDiscount: 1350, totalAmount: subtotal + 500 - 1350},
    }));
  });

  it('rejects a wrong total', async () => {
    await assertFails(h.reserve(as(env, 'guest'), 'BM-4', 'guest', {
      checkInDay: soon(), nights: 2, booking: {totalAmount: 100},
    }));
  });

  it('rejects a past check-in', async () => {
    await assertFails(h.reserve(as(env, 'guest'), 'BM-5', 'guest', {checkInDay: todayNumber() - 1, nights: 2}));
  });

  it('rejects a check-in more than a year away', async () => {
    await assertFails(h.reserve(as(env, 'guest'), 'BM-6', 'guest', {checkInDay: todayNumber() + 366, nights: 2}));
  });

  it('rejects a booking made for someone else', async () => {
    await assertFails(h.reserve(as(env, 'guest'), 'BM-7', 'guest', {
      checkInDay: soon(), nights: 2, booking: {userId: 'guest2'},
    }));
  });

  it('rejects an unverified email', async () => {
    const db = env.authenticatedContext('guest', {email: 'guest@example.test', email_verified: false}).firestore();
    await assertFails(h.reserve(db, 'BM-8', 'guest', {checkInDay: soon(), nights: 2}));
  });

  it('rejects the host booking their own stay', async () => {
    await assertFails(h.reserve(as(env, 'host'), 'BM-9', 'host', {checkInDay: soon(), nights: 2}));
  });

  it('rejects an unpublished stay', async () => {
    await env.withSecurityRulesDisabled((context) =>
      updateDoc(doc(context.firestore(), 'stays', 'stay1'), {approval: 'pending'}));
    await assertFails(h.reserve(as(env, 'guest'), 'BM-10', 'guest', {checkInDay: soon(), nights: 2}));
  });

  it('rejects more guests than the room holds', async () => {
    await assertFails(h.reserve(as(env, 'guest'), 'BM-11', 'guest', {
      checkInDay: soon(), nights: 2, booking: {guestCount: 3},
    }));
  });

  it('rejects a room that does not match the listing', async () => {
    await assertFails(h.reserve(as(env, 'guest'), 'BM-12', 'guest', {
      checkInDay: soon(), nights: 2,
      booking: {room: h.room({pricePerNight: 1}), roomSubtotal: 2, totalAmount: 502},
    }));
  });

  it('rejects a reservation that does not count its nights', async () => {
    await assertFails(h.reserve(as(env, 'guest'), 'BM-13', 'guest', {
      checkInDay: soon(), nights: 2, tamper: {booked: {}},
    }));
  });

  it('rejects a reservation that touches another night', async () => {
    const days = range(soon(), 2);
    await assertFails(h.reserve(as(env, 'guest'), 'BM-16', 'guest', {
      checkInDay: soon(), nights: 2,
      tamper: {booked: {...bookedDelta({}, days, 1), [String(soon() + 9)]: 1}},
    }));
  });

  it('rejects overbooking the last bed', async () => {
    await plant('BM-A', {checkInDay: soon(), nights: 2}, {
      [String(soon())]: 2, [String(soon() + 1)]: 2,
    });
    await assertFails(h.reserve(as(env, 'guest2'), 'BM-17', 'guest2', {checkInDay: soon(), nights: 2}));
  });

  it('rejects a second reservation within the 20-second throttle', async () => {
    const db = as(env, 'guest');
    await assertSucceeds(h.reserve(db, 'BM-18', 'guest', {checkInDay: soon(), nights: 1}));
    await assertFails(h.reserve(db, 'BM-19', 'guest', {checkInDay: soon() + 10, nights: 1}));
  });

  it('rejects a reservation that skips the throttle write', async () => {
    await assertFails(h.reserve(as(env, 'guest'), 'BM-20', 'guest', {
      checkInDay: soon(), nights: 1, tamper: {skipThrottle: true},
    }));
  });

  it('lets only one of two simultaneous reservations take the last bed', async () => {
    await env.withSecurityRulesDisabled((context) =>
      updateDoc(doc(context.firestore(), 'stays', 'stay1'), {rooms: [h.room({bedsAvailable: 1})]}));
    await env.withSecurityRulesDisabled((context) =>
      setDoc(doc(context.firestore(), 'stays', 'stay1'), h.stayData({rooms: [h.room({bedsAvailable: 1})]})));
    const results = await Promise.allSettled([
      h.reserve(as(env, 'guest'), 'BM-S1', 'guest', {checkInDay: soon(), nights: 2, booking: {room: h.room({bedsAvailable: 1})}}),
      h.reserve(as(env, 'guest2'), 'BM-S2', 'guest2', {checkInDay: soon(), nights: 2, booking: {room: h.room({bedsAvailable: 1})}}),
    ]);
    const succeeded = results.filter((result) => result.status === 'fulfilled').length;
    if (succeeded !== 1) throw new Error('expected exactly one success, got ' + succeeded);
  });
});

describe('availability documents', () => {
  it('cannot be written without a matching booking', async () => {
    await assertFails(setDoc(doc(as(env, 'guest'), 'availability', 'stay1_0'), {
      stayId: 'stay1', roomIndex: 0, booked: {}, blocked: {}, lastBooking: 'BM-none', updatedAt: serverTimestamp(),
    }));
  });

  it('are readable by signed-in users only', async () => {
    await assertSucceeds(getDoc(doc(as(env, 'guest'), 'availability', 'stay1_0')));
    await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), 'availability', 'stay1_0')));
  });
});

describe('cancel', () => {
  it('lets the guest cancel before check-in and releases the nights', async () => {
    await plant('BM-C1', {checkInDay: soon(), nights: 2});
    const db = as(env, 'guest');
    await assertSucceeds(h.cancelBooking(db, 'BM-C1'));
    const availability = await h.readAvailability(db, 'stay1', 0);
    if (Object.keys(availability.booked).length) throw new Error('nights still held');
  });

  it('rejects cancelling someone else\'s booking', async () => {
    await plant('BM-C2', {checkInDay: soon(), nights: 2});
    await assertFails(h.cancelBooking(as(env, 'guest2'), 'BM-C2'));
  });

  it('rejects a guest cancelling on or after the check-in day', async () => {
    await plant('BM-C3', {checkInDay: todayNumber(), nights: 2});
    await assertFails(h.cancelBooking(as(env, 'guest'), 'BM-C3'));
  });

  it('rejects releasing more nights than the booking held', async () => {
    await plant('BM-C4', {checkInDay: soon(), nights: 2}, {
      [String(soon())]: 2, [String(soon() + 1)]: 2,
    });
    await assertFails(h.cancelBooking(as(env, 'guest'), 'BM-C4', {
      tamper: {booked: {[String(soon())]: 0, [String(soon() + 1)]: 0}},
    }));
  });

  it('requires a reason when the host cancels', async () => {
    await plant('BM-C5', {checkInDay: soon(), nights: 2});
    await assertFails(h.cancelBooking(as(env, 'host'), 'BM-C5'));
    await assertSucceeds(h.cancelBooking(as(env, 'host'), 'BM-C5', {reason: 'Water supply problem'}));
  });

  it('lets an admin cancel any booking', async () => {
    await plant('BM-C6', {checkInDay: todayNumber(), nights: 1});
    await assertSucceeds(h.cancelBooking(as(env, 'admin'), 'BM-C6'));
  });

  it('rejects changing protected fields while cancelling', async () => {
    await plant('BM-C7', {checkInDay: soon(), nights: 2});
    await assertFails(h.cancelBooking(as(env, 'guest'), 'BM-C7', {tamper: {booking: {totalAmount: 0}}}));
  });
});

describe('reschedule', () => {
  it('moves the nights from the old range to the new one', async () => {
    await plant('BM-R1', {checkInDay: soon(), nights: 2});
    const db = as(env, 'guest');
    await assertSucceeds(h.reschedule(db, 'BM-R1', soon() + 1, 3));
    const availability = await h.readAvailability(db, 'stay1', 0);
    const expected = range(soon() + 1, 3).map(String).sort().join();
    if (Object.keys(availability.booked).sort().join() !== expected) {
      throw new Error('unexpected nights ' + JSON.stringify(availability.booked));
    }
  });

  it('rejects a wrong new price', async () => {
    await plant('BM-R2', {checkInDay: soon(), nights: 2});
    await assertFails(h.reschedule(as(env, 'guest'), 'BM-R2', soon() + 4, 2, {tamper: {booking: {totalAmount: 600}}}));
  });

  it('rejects rescheduling to a full night', async () => {
    await plant('BM-R3', {checkInDay: soon(), nights: 1}, {
      [String(soon())]: 1, [String(soon() + 6)]: 2,
    });
    await assertFails(h.reschedule(as(env, 'guest'), 'BM-R3', soon() + 6, 1));
  });

  it('rejects someone else rescheduling', async () => {
    await plant('BM-R4', {checkInDay: soon(), nights: 2});
    await assertFails(h.reschedule(as(env, 'guest2'), 'BM-R4', soon() + 4, 2));
  });

  it('rejects rescheduling that leaves old nights held', async () => {
    await plant('BM-R5', {checkInDay: soon(), nights: 2});
    const keep = bookedDelta({}, range(soon(), 2), 1);
    await assertFails(h.reschedule(as(env, 'guest'), 'BM-R5', soon() + 4, 2, {
      tamper: {booked: {...keep, ...bookedDelta({}, range(soon() + 4, 2), 1)}},
    }));
  });

  it('rejects a past new date', async () => {
    await plant('BM-R6', {checkInDay: soon(), nights: 2});
    await assertFails(h.reschedule(as(env, 'guest'), 'BM-R6', todayNumber() - 2, 2));
  });
});

describe('trip status, payment and no-show', () => {
  it('walks check-in -> payment, and blocks completion before check-out', async () => {
    await plant('BM-T1', {checkInDay: todayNumber(), nights: 2});
    const host = as(env, 'host');
    await assertSucceeds(updateDoc(doc(host, 'bookings', 'BM-T1'), {status: 'checkedIn'}));
    await assertFails(updateDoc(doc(host, 'bookings', 'BM-T1'), {status: 'completed'}));
    await assertSucceeds(updateDoc(doc(host, 'bookings', 'BM-T1'), {
      paymentStatus: 'paidAtProperty', paidAt: serverTimestamp(), paidRecordedBy: 'host',
    }));
  });

  it('rejects a guest checking themselves in', async () => {
    await plant('BM-T2', {checkInDay: todayNumber(), nights: 2});
    await assertFails(updateDoc(doc(as(env, 'guest'), 'bookings', 'BM-T2'), {status: 'checkedIn'}));
  });

  it('rejects check-in before the check-in day', async () => {
    await plant('BM-T3', {checkInDay: soon(), nights: 2});
    await assertFails(updateDoc(doc(as(env, 'host'), 'bookings', 'BM-T3'), {status: 'checkedIn'}));
  });

  it('rejects recording payment before check-in', async () => {
    await plant('BM-T4', {checkInDay: todayNumber(), nights: 2});
    await assertFails(updateDoc(doc(as(env, 'host'), 'bookings', 'BM-T4'), {
      paymentStatus: 'paidAtProperty', paidAt: serverTimestamp(), paidRecordedBy: 'host',
    }));
  });

  it('completes a paid stay after check-out', async () => {
    await plant('BM-T5', {checkInDay: todayNumber() - 3, nights: 2, booking: {
      status: 'checkedIn', paymentStatus: 'paidAtProperty',
    }});
    await assertSucceeds(updateDoc(doc(as(env, 'host'), 'bookings', 'BM-T5'), {status: 'completed'}));
  });

  it('refuses to complete an unpaid stay', async () => {
    await plant('BM-T6', {checkInDay: todayNumber() - 3, nights: 2, booking: {status: 'checkedIn'}});
    await assertFails(updateDoc(doc(as(env, 'host'), 'bookings', 'BM-T6'), {status: 'completed'}));
  });

  it('marks a no-show only after the check-in day and releases the nights', async () => {
    await plant('BM-T7', {checkInDay: todayNumber() - 1, nights: 3});
    const batch = (db, booked) => {
      const b = writeBatch(db);
      b.update(doc(db, 'bookings', 'BM-T7'), {status: 'noShow', updatedAt: serverTimestamp()});
      b.set(doc(db, 'availability', 'stay1_0'), {
        stayId: 'stay1', roomIndex: 0, booked, blocked: {}, lastBooking: 'BM-T7', updatedAt: serverTimestamp(),
      });
      return b.commit();
    };
    // Only the nights still ahead (today and tomorrow) are released; the night
    // that has already passed (yesterday) stays counted.
    const yesterday = String(todayNumber() - 1);
    await assertFails(batch(as(env, 'guest'), {[yesterday]: 1}));
    await assertFails(batch(as(env, 'host'), {}));
    await assertSucceeds(batch(as(env, 'host'), {[yesterday]: 1}));
  });

  it('rejects a no-show on or before the check-in day', async () => {
    await plant('BM-T8', {checkInDay: todayNumber(), nights: 2});
    const db = as(env, 'host');
    const b = writeBatch(db);
    b.update(doc(db, 'bookings', 'BM-T8'), {status: 'noShow', updatedAt: serverTimestamp()});
    b.set(doc(db, 'availability', 'stay1_0'), {
      stayId: 'stay1', roomIndex: 0, booked: {}, blocked: {}, lastBooking: 'BM-T8', updatedAt: serverTimestamp(),
    });
    await assertFails(b.commit());
  });
});

describe('reviews', () => {
  async function review(db, code, rating, {tamper = {}} = {}) {
    const stay = (await getDoc(doc(db, 'stays', 'stay1'))).data();
    const entry = {
      id: code, userId: 'guest', userName: 'Guest', rating, comment: 'Lovely stay', date: '2026-01-01', hidden: false,
    };
    const count = (stay.reviewCount ?? 0) + 1;
    const sum = (stay.ratingSum ?? 0) + rating;
    const batch = writeBatch(db);
    batch.set(doc(db, 'stays', 'stay1', 'reviews', code), entry);
    batch.update(doc(db, 'stays', 'stay1'), {
      reviewCount: count, ratingSum: sum, rating: sum / count,
      reviews: [entry, ...(stay.reviews ?? [])].slice(0, 12), ...tamper.stay,
    });
    batch.update(doc(db, 'bookings', code), {reviewSubmitted: true});
    return batch.commit();
  }

  it('accepts a review of a completed stay and recomputes the rating', async () => {
    await plant('BM-V1', {checkInDay: todayNumber() - 5, nights: 2, booking: {status: 'completed', paymentStatus: 'paidAtProperty'}});
    const db = as(env, 'guest');
    await assertSucceeds(review(db, 'BM-V1', 4));
    const stay = (await getDoc(doc(db, 'stays', 'stay1'))).data();
    if (stay.reviewCount !== 1 || stay.rating !== 4 || stay.reviews.length !== 1) {
      throw new Error('unexpected stay ' + JSON.stringify(stay));
    }
  });

  it('accepts a second review whose average is not a whole number', async () => {
    await plant('BM-V5', {checkInDay: todayNumber() - 9, nights: 2, booking: {status: 'completed'}});
    await plant('BM-V6', {checkInDay: todayNumber() - 5, nights: 2, booking: {status: 'completed'}});
    const db = as(env, 'guest');
    await assertSucceeds(review(db, 'BM-V5', 4));
    await assertSucceeds(review(db, 'BM-V6', 3));
    const stay = (await getDoc(doc(db, 'stays', 'stay1'))).data();
    if (stay.rating !== 3.5) throw new Error('unexpected ' + stay.rating);
  });

  it('rejects a review before the stay is completed', async () => {
    await plant('BM-V2', {checkInDay: todayNumber() - 5, nights: 2, booking: {status: 'checkedIn'}});
    await assertFails(review(as(env, 'guest'), 'BM-V2', 5));
  });

  it('rejects a review by someone else', async () => {
    await plant('BM-V3', {checkInDay: todayNumber() - 5, nights: 2, booking: {status: 'completed'}});
    await assertFails(review(as(env, 'guest2'), 'BM-V3', 5));
  });

  it('rejects an inflated rating', async () => {
    await plant('BM-V4', {checkInDay: todayNumber() - 5, nights: 2, booking: {status: 'completed'}});
    await assertFails(review(as(env, 'guest'), 'BM-V4', 5, {tamper: {stay: {rating: 5, ratingSum: 50}}}));
  });

  it('rejects a second review of the same booking', async () => {
    await plant('BM-V5', {checkInDay: todayNumber() - 5, nights: 2, booking: {status: 'completed'}});
    const db = as(env, 'guest');
    await assertSucceeds(review(db, 'BM-V5', 3));
    await assertFails(review(db, 'BM-V5', 5));
  });

  it('rejects a rating outside 1-5', async () => {
    await plant('BM-V6', {checkInDay: todayNumber() - 5, nights: 2, booking: {status: 'completed'}});
    await assertFails(review(as(env, 'guest'), 'BM-V6', 6));
  });
});

describe('booking reads', () => {
  it('shows a booking to its guest, host and admin only', async () => {
    await plant('BM-X1', {checkInDay: soon(), nights: 1});
    await assertSucceeds(getDoc(doc(as(env, 'guest'), 'bookings', 'BM-X1')));
    await assertSucceeds(getDoc(doc(as(env, 'host'), 'bookings', 'BM-X1')));
    await assertSucceeds(getDoc(doc(as(env, 'admin'), 'bookings', 'BM-X1')));
    await assertFails(getDoc(doc(as(env, 'guest2'), 'bookings', 'BM-X1')));
    await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), 'bookings', 'BM-X1')));
  });
});

describe('worst-case sizes', () => {
  it('cancels a 14-night booking', async () => {
    await plant('BM-W1', {checkInDay: soon(), nights: 14});
    await assertSucceeds(h.cancelBooking(as(env, 'guest'), 'BM-W1'));
  });

  it('reschedules a 7-night booking to 7 different nights', async () => {
    await plant('BM-W2', {checkInDay: soon(), nights: 7});
    await assertSucceeds(h.reschedule(as(env, 'guest'), 'BM-W2', soon() + 30, 7));
  });

  it('reschedules a 7-night booking to an overlapping range', async () => {
    await plant('BM-W3', {checkInDay: soon(), nights: 7});
    await assertSucceeds(h.reschedule(as(env, 'guest'), 'BM-W3', soon() + 3, 7));
  });

  it('does not reschedule a stay longer than 7 nights (cancel and rebook instead)', async () => {
    await plant('BM-W4', {checkInDay: soon(), nights: 8});
    await assertFails(h.reschedule(as(env, 'guest'), 'BM-W4', soon() + 30, 3));
  });
});
