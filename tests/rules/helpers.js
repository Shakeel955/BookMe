// Test helpers that perform the same writes as the Dart repositories in
// lib/services/*_repository.dart. Keep both sides in step.
const fs = require('node:fs');
const path = require('node:path');
const {initializeTestEnvironment, assertFails, assertSucceeds} = require('@firebase/rules-unit-testing');
const {
  doc, getDoc, setDoc, updateDoc, deleteDoc, writeBatch, serverTimestamp, deleteField, increment, Bytes, getDocs, collection, query, where,
} = require('firebase/firestore');

const projectId = 'demo-bookme-rules';
const todayNumber = () => Math.floor((Date.now() + 5 * 3600 * 1000) / 86400000);
const dateKey = (day) => new Date(day * 86400000).toISOString().slice(0, 10);

async function createEnv() {
  const [host, port] = (process.env.FIRESTORE_EMULATOR_HOST || '127.0.0.1:8080').split(':');
  return initializeTestEnvironment({
    projectId,
    firestore: {
      host, port: Number(port),
      rules: fs.readFileSync(process.env.RULES_FILE || path.join(__dirname, '..', '..', 'firestore.rules'), 'utf8'),
    },
  });
}

const room = (overrides = {}) => ({
  id: 'room-1', name: 'Private Room', pricePerNight: 4500, bedsAvailable: 2,
  guestCapacity: 2, capacityInfo: '2 guests per unit', features: [], ...overrides,
});

function stayData(overrides = {}) {
  return {
    id: 'stay1', hostId: 'host', name: 'Margalla Hostel', type: 'Hostel', area: 'F-7',
    city: 'Islamabad', address: '1 Main Rd', description: 'Quiet', photos: ['https://example.com/a.jpg'],
    amenities: [], houseRules: [], rooms: [room()], approval: 'published',
    startingPricePerNight: 4500, cancellationPolicy: 'Free cancellation before your check-in date.',
    rating: 0, reviewCount: 0, ratingSum: 0, reviews: [], createdAt: new Date(), ...overrides,
  };
}

function userData(uid, overrides = {}) {
  return {
    activeBookings: 0,
    id: uid, name: 'Guest ' + uid, email: uid + '@example.test', phone: '+923001234567',
    university: '', cnicNumber: '', avatarUrl: '', studentStatus: 0, isHost: false, ...overrides,
  };
}

async function seed(env, {users = ['guest', 'guest2', 'host', 'admin'], stays = [stayData()], extra} = {}) {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    for (const uid of users) await setDoc(doc(db, 'users', uid), userData(uid));
    for (const stay of stays) await setDoc(doc(db, 'stays', stay.id), stay);
    await setDoc(doc(db, 'admins', 'admin'), {name: 'Admin'});
    if (extra) await extra(db);
  });
}

const as = (env, uid, claims = {}) => env.authenticatedContext(uid, {
  email: uid + '@example.test', email_verified: true, ...claims,
}).firestore();

const hasField = (data, key) => Object.prototype.hasOwnProperty.call(data, key);

function notification(db, uid, ref, title = 'Notice', message = 'Message') {
  return [doc(db, 'users', uid, 'notifications', 'n-' + Math.random().toString(36).slice(2)), {
    title, message, read: false, createdAt: serverTimestamp(), ref,
  }];
}

// Availability helpers -------------------------------------------------------

async function readAvailability(db, stayId, roomIndex) {
  const snapshot = await getDoc(doc(db, 'availability', stayId + '_' + roomIndex));
  return snapshot.exists() ? snapshot.data() : {booked: {}, blocked: {}};
}

function bookedDelta(booked, days, delta) {
  const next = {...booked};
  for (const day of days) {
    const count = (next[String(day)] ?? 0) + delta;
    if (count <= 0) delete next[String(day)]; else next[String(day)] = count;
  }
  return next;
}

const range = (start, nights) => Array.from({length: nights}, (_, index) => start + index);

// Writes -------------------------------------------------------------------

function bookingPayload(code, uid, overrides = {}) {
  const base = stayData();
  const nights = overrides.nights ?? 2;
  const checkInDay = overrides.checkInDay ?? todayNumber() + 3;
  const roomIndex = overrides.roomIndex ?? 0;
  const pickedRoom = base.rooms[roomIndex];
  const subtotal = pickedRoom.pricePerNight * nights;
  return {
    bookingCode: code, userId: uid, hostId: 'host',
    stay: {
      id: 'stay1', hostId: 'host', name: base.name, type: base.type, area: base.area,
      city: base.city, address: base.address, photos: base.photos.slice(0, 1),
      cancellationPolicy: base.cancellationPolicy, startingPricePerNight: base.startingPricePerNight,
    },
    roomIndex, room: pickedRoom,
    checkIn: dateKey(checkInDay), checkOut: dateKey(checkInDay + nights), checkInDay, nights,
    guestCount: 1, guestName: 'Guest', guestPhone: '+923001234567',
    roomSubtotal: subtotal, serviceFee: 500, studentDiscount: 0, promoDiscount: 0,
    totalAmount: subtotal + 500, status: 'confirmed', bookingDate: serverTimestamp(),
    paymentMethod: 'Pay at property', paymentStatus: 'dueAtProperty',
    updatedAt: serverTimestamp(), reviewSubmitted: false, ...overrides.booking,
  };
}

// Mirrors BookingRepository.reserve. `tamper` may change the payload / availability.
async function reserve(db, code, uid, {tamper = {}, ...options} = {}) {
  const payload = bookingPayload(code, uid, options);
  const available = await readAvailability(db, 'stay1', payload.roomIndex);
  const days = range(payload.checkInDay, payload.nights);
  const batch = writeBatch(db);
  batch.set(doc(db, 'bookings', code), {...payload, ...tamper.booking});
  batch.set(doc(db, 'availability', 'stay1_' + payload.roomIndex), {
    stayId: 'stay1', roomIndex: payload.roomIndex,
    booked: tamper.booked ?? bookedDelta(available.booked ?? {}, days, 1),
    blocked: available.blocked ?? {}, lastBooking: code, updatedAt: serverTimestamp(), ...tamper.availability,
  });
  if (!tamper.skipThrottle) batch.update(doc(db, 'users', uid), tamper.userUpdate ?? {lastActionAt: serverTimestamp(), activeBookings: increment(1)});
  batch.set(...notification(db, uid, {type: 'booking', id: code}));
  batch.set(...notification(db, 'host', {type: 'booking', id: code}));
  return batch.commit();
}

async function cancelBooking(db, code, {reason, tamper = {}, skipRelease = false} = {}) {
  const snapshot = await getDoc(doc(db, 'bookings', code));
  const booking = snapshot.data();
  const available = await readAvailability(db, booking.stay.id, booking.roomIndex);
  const batch = writeBatch(db);
  batch.update(doc(db, 'bookings', code), {
    status: 'cancelled', paymentStatus: 'cancelled', updatedAt: serverTimestamp(),
    ...(reason ? {cancelReason: reason} : {}), ...tamper.booking,
  });
  batch.set(doc(db, 'availability', booking.stay.id + '_' + booking.roomIndex), {
    stayId: booking.stay.id, roomIndex: booking.roomIndex,
    booked: tamper.booked ?? bookedDelta(available.booked, range(booking.checkInDay, booking.nights), -1),
    blocked: available.blocked ?? {}, lastBooking: code, updatedAt: serverTimestamp(),
  });
  if (!skipRelease) batch.update(doc(db, 'users', booking.userId), {activeBookings: increment(-1), releasedBooking: code});
  return batch.commit();
}

async function reschedule(db, code, newStart, newNights, {tamper = {}} = {}) {
  const snapshot = await getDoc(doc(db, 'bookings', code));
  const booking = snapshot.data();
  const available = await readAvailability(db, booking.stay.id, booking.roomIndex);
  const oldDays = range(booking.checkInDay, booking.nights);
  const subtotal = booking.room.pricePerNight * newNights;
  const batch = writeBatch(db);
  batch.update(doc(db, 'bookings', code), {
    checkIn: dateKey(newStart), checkOut: dateKey(newStart + newNights), checkInDay: newStart,
    nights: newNights, roomSubtotal: subtotal, studentDiscount: 0, totalAmount: subtotal + 500,
    updatedAt: serverTimestamp(), ...tamper.booking,
  });
  batch.set(doc(db, 'availability', booking.stay.id + '_' + booking.roomIndex), {
    stayId: booking.stay.id, roomIndex: booking.roomIndex,
    booked: tamper.booked ?? bookedDelta(bookedDelta(available.booked, oldDays, -1), range(newStart, newNights), 1),
    blocked: available.blocked ?? {}, lastBooking: code, updatedAt: serverTimestamp(),
  });
  return batch.commit();
}

module.exports = {
  assertFails, assertSucceeds, createEnv, seed, as, stayData, userData, room, todayNumber, dateKey,
  reserve, cancelBooking, reschedule, readAvailability, bookedDelta, range, notification, hasField,
  bookingPayload, Bytes, increment, getDocs, collection, query, where, doc, getDoc, setDoc, updateDoc, deleteDoc, writeBatch, serverTimestamp, deleteField,
};
