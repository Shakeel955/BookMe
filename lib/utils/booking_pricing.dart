/// Booking prices in whole rupees. firestore.rules uses the same formula, so
/// any change here must be made there too.
const int serviceFeeRupees = 500;
const int maxBookingNights = 14;

class BookingPrice {
  final int roomSubtotal;
  final int serviceFee;
  final int studentDiscount;
  final int promoDiscount;
  final int total;

  const BookingPrice({
    required this.roomSubtotal,
    required this.serviceFee,
    required this.studentDiscount,
    required this.promoDiscount,
    required this.total,
  });
}

BookingPrice calculateBookingPrice({
  required int roomPrice,
  required int nights,
  required bool isStudentVerified,
  int serviceFee = serviceFeeRupees,
  int promoDiscount = 0,
}) {
  if (roomPrice <= 0) {
    throw ArgumentError.value(
      roomPrice,
      'roomPrice',
      'Must be greater than zero.',
    );
  }
  if (nights < 1 || nights > maxBookingNights) {
    throw ArgumentError.value(nights, 'nights', 'Must be between 1 and 14.');
  }
  if (promoDiscount < 0) {
    throw ArgumentError.value(
      promoDiscount,
      'promoDiscount',
      'Cannot be negative.',
    );
  }

  final roomSubtotal = roomPrice * nights;
  final studentDiscount = isStudentVerified && nights >= 3
      ? roomSubtotal ~/ 10
      : 0;
  final total = roomSubtotal + serviceFee - studentDiscount - promoDiscount;

  return BookingPrice(
    roomSubtotal: roomSubtotal,
    serviceFee: serviceFee,
    studentDiscount: studentDiscount,
    promoDiscount: promoDiscount,
    total: total < 0 ? 0 : total,
  );
}
