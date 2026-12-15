const {createHash} = require('node:crypto');
const {HttpsError} = require('firebase-functions/v2/https');

const dayMillis = 24 * 60 * 60 * 1000;

function todayInPakistan(now = Date.now()) {
  return new Date(now + 5 * 60 * 60 * 1000).toISOString().slice(0, 10);
}

function calendarDay(value) {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) {
    throw new HttpsError('invalid-argument', 'Select valid booking dates.');
  }
  const date = new Date(value + 'T00:00:00Z');
  if (isNaN(date.getTime()) || date.toISOString().slice(0, 10) !== value) {
    throw new HttpsError('invalid-argument', 'Select valid booking dates.');
  }
  return date;
}

function reservationDays(checkIn, checkOut, today = todayInPakistan()) {
  const first = calendarDay(checkIn);
  const last = calendarDay(checkOut);
  const nights = (last - first) / dayMillis;
  if (checkIn < today || first - calendarDay(today) > 365 * dayMillis) {
    throw new HttpsError('invalid-argument', 'Choose a check-in within the next year.');
  }
  if (nights < 1 || nights > 14) {
    throw new HttpsError('invalid-argument', 'A reservation can be 1 to 14 nights.');
  }
  return Array.from({length: nights}, (_, index) =>
    new Date(first.getTime() + index * dayMillis).toISOString().slice(0, 10)
  );
}

function roomNightId(stayId, roomId, day) {
  return createHash('sha256').update(JSON.stringify([stayId, roomId, day])).digest('hex');
}

function priceForStay(roomPrice, nights, verifiedStudent) {
  const roomSubtotal = Math.round(roomPrice * 100) * nights;
  const serviceFee = 50000;
  const studentDiscount = verifiedStudent && nights >= 3
    ? Math.round(roomSubtotal / 10)
    : 0;
  return {
    roomSubtotal: roomSubtotal / 100,
    serviceFee: serviceFee / 100,
    studentDiscount: studentDiscount / 100,
    promoDiscount: 0,
    totalAmount: (roomSubtotal + serviceFee - studentDiscount) / 100,
  };
}

function id(value, label = 'identifier') {
  if (typeof value !== 'string' || !/^[a-zA-Z0-9_-]{1,90}$/.test(value)) {
    throw new HttpsError('invalid-argument', 'Invalid ' + label + '.');
  }
  return value;
}

function text(value, label, max, optional = false) {
  const cleaned = typeof value === 'string' ? value.trim() : '';
  if ((!optional && !cleaned) || cleaned.length > max) {
    throw new HttpsError('invalid-argument', label + ' must be between ' +
      (optional ? '0' : '1') + ' and ' + max + ' characters.');
  }
  return cleaned;
}

function integer(value, label, min, max) {
  if (!Number.isInteger(value) || value < min || value > max) {
    throw new HttpsError('invalid-argument', label + ' must be between ' + min + ' and ' + max + '.');
  }
  return value;
}

module.exports = {todayInPakistan, calendarDay, reservationDays, roomNightId, priceForStay, id, text, integer};
