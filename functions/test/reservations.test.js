const assert = require('node:assert/strict');
const test = require('node:test');
const {todayInPakistan, reservationDays, roomNightId, priceForStay} = require('../reservations');

test('Pakistan date rolls forward at midnight local time', () => {
  assert.equal(todayInPakistan(Date.parse('2026-12-15T19:00:00Z')), '2026-12-16');
});

test('bookable nights include the arrival date and exclude checkout', () => {
  assert.deepEqual(
    reservationDays('2026-12-31', '2027-01-02', '2026-12-15'),
    ['2026-12-31', '2027-01-01'],
  );
  assert.equal(reservationDays('2026-12-15', '2026-12-29', '2026-12-15').length, 14);
  assert.throws(() => reservationDays('2026-12-15', '2026-12-30', '2026-12-15'));
  assert.throws(() => reservationDays('2026-12-14', '2026-12-15', '2026-12-15'));
  assert.throws(() => reservationDays('2027-02-30', '2027-03-03', '2026-12-15'));
});

test('room availability keys are distinct across room types and dates', () => {
  assert.notEqual(roomNightId('a-b', 'c', '2026-12-20'), roomNightId('a', 'b-c', '2026-12-20'));
  assert.notEqual(roomNightId('a', 'c', '2026-12-20'), roomNightId('a', 'c', '2026-12-21'));
});

test('prices are computed in minor currency units with the student rate', () => {
  assert.deepEqual(priceForStay(4000, 3, true), {
    roomSubtotal: 12000, serviceFee: 500, studentDiscount: 1200,
    promoDiscount: 0, totalAmount: 11300,
  });
  assert.equal(priceForStay(4000, 2, true).totalAmount, 8500);
  assert.equal(priceForStay(4000, 3, false).totalAmount, 12500);
});
