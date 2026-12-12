import 'stay_model.dart';

enum BookingStatus {
  pending,
  confirmed,
  checkedIn,
  completed,
  cancelled,
}

class SplitShare {
  final String personName;
  final String phone;
  final double amount;
  final bool isPaid;

  SplitShare({
    required this.personName,
    required this.phone,
    required this.amount,
    required this.isPaid,
  });
}

class BookingModel {
  final String bookingCode; // e.g. BM-9482
  final StayModel stay;
  final RoomOption room;
  final DateTime checkIn;
  final DateTime checkOut;
  final int nights;
  final int guestCount;
  final String guestName;
  final String cnicNumber;
  final String guestPhone;
  final double roomSubtotal;
  final double serviceFee; // PKR 500 flat
  final double studentDiscount; // 10% on 3+ nights if student verified
  final double promoDiscount;
  final double totalAmount;
  final String paymentMethod; // JazzCash, Easypaisa, Credit/Debit Card
  final BookingStatus status;
  final DateTime bookingDate;
  final String qrCodeData;
  final List<SplitShare> splitShares;

  BookingModel({
    required this.bookingCode,
    required this.stay,
    required this.room,
    required this.checkIn,
    required this.checkOut,
    required this.nights,
    required this.guestCount,
    required this.guestName,
    required this.cnicNumber,
    required this.guestPhone,
    required this.roomSubtotal,
    required this.serviceFee,
    required this.studentDiscount,
    required this.promoDiscount,
    required this.totalAmount,
    required this.paymentMethod,
    required this.status,
    required this.bookingDate,
    required this.qrCodeData,
    this.splitShares = const [],
  });
}
