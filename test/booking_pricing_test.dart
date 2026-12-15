import 'package:book_me/utils/booking_pricing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('applies the verified student offer to a 3-night booking', () {
    final price = calculateBookingPrice(
      roomPrice: 4500,
      nights: 3,
      isStudentVerified: true,
    );

    expect(price.roomSubtotal, 13500);
    expect(price.serviceFee, 500);
    expect(price.studentDiscount, 1350);
    expect(price.total, 12650);
  });

  test('does not apply the student offer below 3 nights', () {
    final price = calculateBookingPrice(
      roomPrice: 4500,
      nights: 2,
      isStudentVerified: true,
    );

    expect(price.studentDiscount, 0);
    expect(price.total, 9500);
  });

  test('does not allow a negative total', () {
    final price = calculateBookingPrice(
      roomPrice: 100,
      nights: 1,
      isStudentVerified: false,
      promoDiscount: 10000,
    );

    expect(price.total, 0);
  });

  test('rejects nights outside the 1-14 range', () {
    expect(
      () => calculateBookingPrice(
        roomPrice: 100,
        nights: 15,
        isStudentVerified: false,
      ),
      throwsArgumentError,
    );
  });
}
