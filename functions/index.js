const {initializeApp} = require('firebase-admin/app');
const {getFirestore, FieldValue} = require('firebase-admin/firestore');
const {onCall, HttpsError} = require('firebase-functions/v2/https');
const {
  todayInPakistan, reservationDays, roomNightId, priceForStay, id, text, integer,
} = require('./reservations');

initializeApp();
const db = getFirestore();
const users = db.collection('users');
const stays = db.collection('stays');
const bookings = db.collection('bookings');
const inventory = db.collection('room_nights');
const verifications = db.collection('student_verifications');
const activeStatuses = new Set(['confirmed', 'pending']);

function isAdmin(auth) {
  return auth.token.admin === true && auth.token.email_verified === true;
}

function requireAdmin(auth) {
  if (!isAdmin(auth)) {
    throw new HttpsError('permission-denied', 'Administrator access is required.');
  }
}

function notify(transaction, uid, title, message) {
  transaction.create(users.doc(uid).collection('notifications').doc(), {
    title, message, read: false, createdAt: FieldValue.serverTimestamp(),
  });
}

function validateContact(data) {
  const guestName = text(data.guestName, 'Guest name', 100);
  const guestPhone = text(data.guestPhone, 'Guest phone', 30);
  if (!/^\+?[\d ()-]+$/.test(guestPhone) ||
      guestPhone.replace(/\D/g, '').length < 7 ||
      guestPhone.replace(/\D/g, '').length > 15) {
    throw new HttpsError('invalid-argument', 'Enter a valid phone number.');
  }
  return {guestName, guestPhone};
}

function dayKey(value) {
  return (typeof value === 'string' ? value : value.toDate().toISOString()).slice(0, 10);
}

function staySnapshot(stay, stayId) {
  return {
    id: stayId,
    hostId: stay.hostId,
    name: stay.name,
    type: stay.type,
    area: stay.area,
    city: stay.city,
    address: stay.address,
    photos: (stay.photos ?? []).slice(0, 1),
    cancellationPolicy: stay.cancellationPolicy,
    startingPricePerNight: stay.startingPricePerNight,
  };
}

async function updateAvailability(transaction, stayId, room, add, remove) {
  const changes = new Map();
  for (const day of remove) changes.set(day, -1);
  for (const day of add) changes.set(day, (changes.get(day) ?? 0) + 1);
  const days = [...changes].filter(([, delta]) => delta !== 0);
  if (!days.length) return;
  const refs = days.map(([day]) => inventory.doc(roomNightId(stayId, room.id, day)));
  const snapshots = await transaction.getAll(...refs);

  for (const [index, [day, delta]] of days.entries()) {
    const current = snapshots[index].data()?.count ?? 0;
    const count = current + delta;
    if (delta > 0 && count > room.bedsAvailable) {
      throw new HttpsError('failed-precondition', 'This room is unavailable for ' + day + '. Try different dates.');
    }
    if (count < 0) {
      throw new HttpsError('failed-precondition', 'Availability needs to be reconciled. Contact BookMe.');
    }
    if (count === 0) {
      transaction.delete(refs[index]);
    } else {
      transaction.set(refs[index], {stayId, roomId: room.id, day, count});
    }
  }
}

async function reserve(auth, data) {
  const bookingCode = id(data.bookingCode, 'booking reference');
  const stayId = id(data.stayId, 'stay');
  const roomId = id(data.roomId, 'room');
  const dates = reservationDays(data.checkIn, data.checkOut);
  const guestCount = integer(data.guestCount, 'Guests', 1, 20);
  const contact = validateContact(data);
  const ref = bookings.doc(bookingCode);

  await db.runTransaction(async (transaction) => {
    const existing = await transaction.get(ref);
    if (existing.exists) {
      const previous = existing.data();
      if (previous.userId !== auth.uid) {
        throw new HttpsError('already-exists', 'This booking reference is unavailable.');
      }
      if (previous.stay.id !== stayId || previous.room.id !== roomId ||
          dayKey(previous.checkIn) !== data.checkIn || dayKey(previous.checkOut) !== data.checkOut ||
          previous.guestCount !== guestCount || previous.guestName !== contact.guestName ||
          previous.guestPhone !== contact.guestPhone) {
        throw new HttpsError('already-exists', 'This reservation was already saved. Open My trips for its details.');
      }
      return;
    }
    const [stayDocument, profile] = await transaction.getAll(stays.doc(stayId), users.doc(auth.uid));
    const stay = stayDocument.data();
    if (!profile.exists) throw new HttpsError('failed-precondition', 'Complete your account profile first.');
    if (stay?.approval !== 'published') {
      throw new HttpsError('not-found', 'This stay is unavailable.');
    }
    if (stay.hostId === auth.uid) {
      throw new HttpsError('failed-precondition', 'You cannot book your own listing.');
    }
    const room = stay.rooms?.find((option) => option.id === roomId);
    if (!room || guestCount > (room.guestCapacity ?? 1)) {
      throw new HttpsError('failed-precondition', 'Choose a room with space for all guests.');
    }
    await updateAvailability(transaction, stayId, room, dates, []);

    const price = priceForStay(room.pricePerNight, dates.length, profile.data().studentStatus === 2);
    transaction.create(ref, {
      bookingCode, userId: auth.uid, hostId: stay.hostId, stay: staySnapshot(stay, stayId), room,
      checkIn: data.checkIn, checkOut: data.checkOut, nights: dates.length, guestCount, ...contact,
      ...price, status: 'confirmed', bookingDate: FieldValue.serverTimestamp(),
      paymentMethod: 'Pay at property', paymentStatus: 'dueAtProperty', heldDates: dates,
    });
    notify(transaction, auth.uid, 'Reservation confirmed', 'Your reservation at ' + stay.name + ' is confirmed.');
    notify(transaction, stay.hostId, 'New reservation', 'A guest reserved ' + room.name + ' at ' + stay.name + '.');
  });
  return {bookingCode};
}

async function changeReservation(auth, data, cancel) {
  const bookingCode = id(data.bookingCode, 'booking reference');
  const ref = bookings.doc(bookingCode);
  const dates = cancel ? [] : reservationDays(data.checkIn, data.checkOut);
  await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(ref);
    const booking = snapshot.data();
    const adminCancellation = cancel && isAdmin(auth);
    if (!booking || (booking.userId !== auth.uid && !adminCancellation)) {
      throw new HttpsError('not-found', 'Reservation not found.');
    }
    if (cancel && booking.status === 'cancelled') return;
    if (!activeStatuses.has(booking.status) ||
        (dayKey(booking.checkIn) <= todayInPakistan() && !adminCancellation)) {
      throw new HttpsError('failed-precondition', 'This reservation cannot be changed.');
    }
    if (booking.paymentMethod !== 'Pay at property') {
      throw new HttpsError('failed-precondition', 'Contact BookMe to change this reservation.');
    }
    if (!cancel && data.checkIn === dayKey(booking.checkIn) &&
        data.checkOut === dayKey(booking.checkOut)) return;

    const stayId = booking.stay.id;
    let room = booking.room;
    let price;
    if (!cancel) {
      const [stay, profile] = await transaction.getAll(stays.doc(stayId), users.doc(booking.userId));
      const listing = stay.data();
      room = listing?.rooms?.find((option) => option.id === booking.room.id);
      if (listing?.approval !== 'published' || !room || room.guestCapacity < booking.guestCount) {
        throw new HttpsError('failed-precondition', 'This room is no longer accepting changes.');
      }
      price = priceForStay(booking.room.pricePerNight, dates.length, profile.data()?.studentStatus === 2);
    }
    await updateAvailability(transaction, stayId, room, dates, booking.heldDates ?? []);

    transaction.update(ref, cancel
      ? {status: 'cancelled', paymentStatus: 'cancelled', heldDates: []}
      : {checkIn: data.checkIn, checkOut: data.checkOut, nights: dates.length, heldDates: dates, ...price});
    const title = cancel ? 'Reservation cancelled' : 'Reservation dates changed';
    const message = booking.stay.name + ' · ' + bookingCode;
    notify(transaction, booking.userId, title, message);
    if (booking.hostId) notify(transaction, booking.hostId, title, message);
  });
  return {bookingCode};
}

async function submitListing(auth, data) {
  const name = text(data.name, 'Property name', 100);
  const type = text(data.type, 'Property type', 30);
  if (!['Hostel', 'Hotel', 'Guest House'].includes(type)) {
    throw new HttpsError('invalid-argument', 'Pick a supported property type.');
  }
  const area = text(data.area, 'Area', 100);
  const city = text(data.city, 'City', 100);
  const address = text(data.address, 'Address', 220);
  const description = text(data.description, 'Description', 2000);
  if (!Array.isArray(data.photos) || data.photos.length < 1 || data.photos.length > 8) {
    throw new HttpsError('invalid-argument', 'Add between 1 and 8 property photo links.');
  }
  const photos = data.photos.map((value) => {
    const link = text(value, 'Photo link', 1000);
    try {
      const url = new URL(link);
      if (url.protocol !== 'https:' || url.username || url.password) throw new Error();
      return url.href;
    } catch {
      throw new HttpsError('invalid-argument', 'Each photo must be a public HTTPS image link.');
    }
  });
  const amenities = text(data.amenities, 'Amenities', 500, true)
    .split(',').map((item) => item.trim()).filter(Boolean).slice(0, 20);
  const houseRules = text(data.houseRules, 'House rules', 500, true)
    .split('\n').map((item) => item.trim()).filter(Boolean).slice(0, 20);
  if (!Array.isArray(data.rooms) || data.rooms.length < 1 || data.rooms.length > 10) {
    throw new HttpsError('invalid-argument', 'Add between 1 and 10 room types.');
  }
  const rooms = data.rooms.map((option, index) => {
    if (!option || typeof option !== 'object') {
      throw new HttpsError('invalid-argument', 'Enter valid room details.');
    }
    const guestCapacity = integer(option.guestCapacity, 'Guests per unit', 1, 20);
    return {
      id: 'room-' + (index + 1),
      name: text(option.name, 'Room name', 100),
      pricePerNight: integer(option.pricePerNight, 'Nightly price', 1, 1000000),
      bedsAvailable: integer(option.bedsAvailable, 'Bookable units', 1, 500),
      guestCapacity,
      capacityInfo: guestCapacity === 1 ? '1 guest per unit' : guestCapacity + ' guests per unit',
      features: [],
    };
  });

  const ref = stays.doc(id(data.listingId, 'listing reference'));
  await db.runTransaction(async (transaction) => {
    const existing = await transaction.get(ref);
    if (existing.exists) {
      if (existing.data().hostId === auth.uid) return;
      throw new HttpsError('already-exists', 'This listing reference is unavailable.');
    }
    const profile = await transaction.get(users.doc(auth.uid));
    if (!profile.exists) throw new HttpsError('failed-precondition', 'Complete your account profile first.');
    transaction.create(ref, {
      id: ref.id, hostId: auth.uid, name, type, area, city, address, description, photos, amenities,
      houseRules, rooms, approval: 'pending', createdAt: FieldValue.serverTimestamp(),
      startingPricePerNight: Math.min(...rooms.map((room) => room.pricePerNight)),
      cancellationPolicy: 'Free cancellation before your check-in date.',
      rating: 0, reviewCount: 0, reviews: [],
    });
    transaction.update(users.doc(auth.uid), {isHost: true});
    notify(transaction, auth.uid, 'Listing submitted', name + ' is waiting for approval.');
  });
  return {listingId: ref.id};
}

async function decideListing(auth, data) {
  requireAdmin(auth);
  const ref = stays.doc(id(data.listingId, 'listing'));
  const decision = data.decision;
  if (!['published', 'rejected', 'archived'].includes(decision)) {
    throw new HttpsError('invalid-argument', 'Choose a valid listing decision.');
  }
  await db.runTransaction(async (transaction) => {
    const stay = (await transaction.get(ref)).data();
    if (!stay) throw new HttpsError('not-found', 'Listing not found.');
    if (stay.approval === decision) return;
    if ((decision === 'archived' && stay.approval !== 'published') ||
        (decision !== 'archived' && stay.approval !== 'pending')) {
      throw new HttpsError('failed-precondition', 'This listing has already been reviewed.');
    }
    transaction.update(ref, {approval: decision, reviewedAt: FieldValue.serverTimestamp(), reviewedBy: auth.uid});
    notify(transaction, stay.hostId, 'Listing ' + decision, stay.name);
  });
  return {updated: true};
}

async function submitVerification(auth, data) {
  const university = text(data.university, 'Institution', 160);
  const idNumber = text(data.idNumber, 'Student ID', 100);
  const studentEmail = text(data.studentEmail, 'Institutional email', 180);
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(studentEmail)) {
    throw new HttpsError('invalid-argument', 'Enter a valid institutional email.');
  }
  const ref = verifications.doc(auth.uid);
  await db.runTransaction(async (transaction) => {
    const [request, profile] = await transaction.getAll(ref, users.doc(auth.uid));
    if (!profile.exists) throw new HttpsError('failed-precondition', 'Complete your account profile first.');
    if (profile.data().studentStatus === 2) return;
    if (request.data()?.status === 'pending') return;
    transaction.set(ref, {
      userId: auth.uid, university, idNumber, studentEmail, name: profile.data().name,
      status: 'pending', submittedAt: FieldValue.serverTimestamp(),
    });
    transaction.update(users.doc(auth.uid), {studentStatus: 1, university});
  });
  return {submitted: true};
}

async function decideVerification(auth, data) {
  requireAdmin(auth);
  const uid = id(data.userId, 'account');
  if (typeof data.approve !== 'boolean') {
    throw new HttpsError('invalid-argument', 'Choose approve or reject.');
  }
  const ref = verifications.doc(uid);
  const status = data.approve ? 'verified' : 'rejected';
  await db.runTransaction(async (transaction) => {
    const verification = (await transaction.get(ref)).data();
    if (verification?.status === status) return;
    if (verification?.status !== 'pending') {
      throw new HttpsError('failed-precondition', 'This request is no longer pending.');
    }
    transaction.update(ref, {status, reviewedBy: auth.uid, reviewedAt: FieldValue.serverTimestamp()});
    transaction.update(users.doc(uid), {studentStatus: data.approve ? 2 : 3});
    notify(transaction, uid, 'Student verification ' + status, verification.university);
  });
  return {updated: true};
}

async function updateTripStatus(auth, data) {
  const ref = bookings.doc(id(data.bookingCode, 'booking reference'));
  const status = data.status;
  if (status !== 'checkedIn' && status !== 'completed') {
    throw new HttpsError('invalid-argument', 'Invalid booking status.');
  }
  await db.runTransaction(async (transaction) => {
    const booking = (await transaction.get(ref)).data();
    if (!booking || (booking.hostId !== auth.uid && !isAdmin(auth))) {
      throw new HttpsError('not-found', 'Reservation not found.');
    }
    if (booking.status === status) return;
    const today = todayInPakistan();
    const canCheckIn = status === 'checkedIn' && booking.status === 'confirmed' &&
      dayKey(booking.checkIn) <= today && dayKey(booking.checkOut) > today;
    const canComplete = status === 'completed' && booking.status === 'checkedIn' &&
      dayKey(booking.checkOut) <= today && booking.paymentStatus !== 'dueAtProperty';
    if (!canCheckIn && !canComplete) {
      throw new HttpsError('failed-precondition', 'This action is unavailable for the current reservation dates or status.');
    }
    transaction.update(ref, {status});
    notify(transaction, booking.userId, status === 'checkedIn' ? 'Checked in' : 'Stay completed', booking.stay.name);
  });
  return {updated: true};
}

async function recordPayment(auth, data) {
  const ref = bookings.doc(id(data.bookingCode, 'booking reference'));
  await db.runTransaction(async (transaction) => {
    const booking = (await transaction.get(ref)).data();
    if (!booking || (booking.hostId !== auth.uid && !isAdmin(auth))) {
      throw new HttpsError('not-found', 'Reservation not found.');
    }
    if (booking.paymentStatus === 'paidAtProperty') return;
    if (booking.status !== 'checkedIn' || booking.paymentStatus !== 'dueAtProperty') {
      throw new HttpsError('failed-precondition', 'Payment can be recorded after check-in.');
    }
    transaction.update(ref, {
      paymentStatus: 'paidAtProperty', paidAt: FieldValue.serverTimestamp(), paidRecordedBy: auth.uid,
    });
    notify(transaction, booking.userId, 'Payment received', 'The property recorded your payment for ' + ref.id + '.');
  });
  return {updated: true};
}

async function review(auth, data) {
  const ref = bookings.doc(id(data.bookingCode, 'booking reference'));
  const rating = integer(data.rating, 'Rating', 1, 5);
  const comment = text(data.comment, 'Review', 1000);
  await db.runTransaction(async (transaction) => {
    const trip = (await transaction.get(ref)).data();
    if (!trip || trip.userId !== auth.uid || trip.status !== 'completed') {
      throw new HttpsError('failed-precondition', 'Reviews are available after a completed stay.');
    }
    if (trip.reviewSubmitted === true) return;
    const stayRef = stays.doc(trip.stay.id);
    const stay = (await transaction.get(stayRef)).data();
    if (!stay) throw new HttpsError('not-found', 'Listing not found.');
    const previousCount = stay.reviewCount ?? 0;
    const count = previousCount + 1;
    const sum = (stay.ratingSum ?? (stay.rating ?? 0) * previousCount) + rating;
    const entry = {
      id: stays.doc().id,
      userName: trip.guestName.trim().split(/\s+/)[0],
      rating, comment, date: todayInPakistan(),
    };
    transaction.create(stayRef.collection('reviews').doc(entry.id), entry);
    transaction.update(stayRef, {
      reviewCount: count, ratingSum: sum, rating: sum / count,
      reviews: [entry, ...(stay.reviews ?? [])].slice(0, 12),
    });
    transaction.update(ref, {reviewSubmitted: true});
  });
  return {submitted: true};
}

const actions = new Map([
  ['reserve', reserve],
  ['cancel', (auth, data) => changeReservation(auth, data, true)],
  ['reschedule', (auth, data) => changeReservation(auth, data, false)],
  ['submitListing', submitListing],
  ['decideListing', decideListing],
  ['submitVerification', submitVerification],
  ['decideVerification', decideVerification],
  ['updateTripStatus', updateTripStatus],
  ['recordPayment', recordPayment],
  ['review', review],
]);

exports.bookMe = onCall({region: 'asia-south1', timeoutSeconds: 30}, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in to continue.');
  const data = request.data;
  if (!data || typeof data !== 'object' || !actions.has(data.action)) {
    throw new HttpsError('invalid-argument', 'Unknown BookMe action.');
  }
  return actions.get(data.action)(request.auth, data);
});
