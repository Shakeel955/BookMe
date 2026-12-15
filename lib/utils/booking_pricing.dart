class BookingPrice {
  final double roomSubtotal;
  final double serviceFee;
  final double studentDiscount;
  final double promoDiscount;
  final double total;

  const BookingPrice({
    required this.roomSubtotal,
    required this.serviceFee,
    required this.studentDiscount,
    required this.promoDiscount,
    required this.total,
  });
}

BookingPrice calculateBookingPrice({
  required double roomPrice,
  required int nights,
  required bool isStudentVerified,
  double serviceFee = 500,
  double promoDiscount = 0,
}) {
  if (roomPrice <= 0) {
    throw ArgumentError.value(
      roomPrice,
      'roomPrice',
      'Must be greater than zero.',
    );
  }
  if (nights < 1 || nights > 14) {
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
      ? roomSubtotal * 0.10
      : 0.0;
  final total = (roomSubtotal + serviceFee - studentDiscount - promoDiscount)
      .clamp(0.0, double.infinity)
      .toDouble();

  return BookingPrice(
    roomSubtotal: roomSubtotal,
    serviceFee: serviceFee,
    studentDiscount: studentDiscount,
    promoDiscount: promoDiscount,
    total: total,
  );
}
