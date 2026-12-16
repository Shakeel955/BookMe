import 'package:book_me/models/booking_model.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> booking(Object? status) => {
  'bookingCode': 'BM-1',
  'stay': {'id': 'stay1', 'name': 'Hostel'},
  'room': {'id': 'room-1', 'name': 'Dorm', 'pricePerNight': 2500},
  'checkIn': '2026-03-01',
  'checkOut': '2026-03-04',
  'nights': 3,
  'guestName': 'Ayesha',
  'roomSubtotal': 7500,
  'serviceFee': 500,
  'totalAmount': 8000,
  'status': status,
  'userId': 'guest',
  'paymentStatus': 'dueAtProperty',
};

void main() {
  test('reads every status by name', () {
    for (final status in BookingStatus.values) {
      expect(BookingModel.fromMap(booking(status.name)).status, status);
    }
  });

  test('reads a no-show and labels it', () {
    final parsed = BookingModel.fromMap(booking('noShow'));
    expect(parsed.status, BookingStatus.noShow);
    expect(bookingStatusLabel(parsed.status), 'No-show');
  });

  test('an unknown or old status falls back to confirmed', () {
    expect(
      BookingModel.fromMap(booking('pending')).status,
      BookingStatus.confirmed,
    );
    expect(BookingModel.fromMap(booking(null)).status, BookingStatus.confirmed);
  });

  test('keeps the amounts and dates through a round trip', () {
    final parsed = BookingModel.fromMap(booking('confirmed'));
    expect(parsed.nights, 3);
    expect(parsed.totalAmount, 8000);
    expect(parsed.checkIn, DateTime(2026, 3, 1));
    expect(parsed.toMap()['status'], 'confirmed');
    expect(parsed.toMap()['paymentStatus'], 'dueAtProperty');
  });
}
