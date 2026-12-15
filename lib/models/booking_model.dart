import 'stay_model.dart';

enum BookingStatus { pending, confirmed, checkedIn, completed, cancelled }

String bookingStatusLabel(BookingStatus status) => switch (status) {
  BookingStatus.pending => 'Pending',
  BookingStatus.confirmed => 'Confirmed',
  BookingStatus.checkedIn => 'Checked in',
  BookingStatus.completed => 'Completed',
  BookingStatus.cancelled => 'Cancelled',
};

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

  factory SplitShare.fromMap(Map<String, dynamic> map) {
    return SplitShare(
      personName: map['personName']?.toString() ?? '',
      phone: map['phone']?.toString() ?? '',
      amount: (map['amount'] as num?)?.toDouble() ?? 0,
      isPaid: map['isPaid'] == true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'personName': personName,
      'phone': phone,
      'amount': amount,
      'isPaid': isPaid,
    };
  }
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
  final String userId;
  final bool reviewSubmitted;
  final String paymentStatus;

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
    this.userId = '',
    this.reviewSubmitted = false,
    this.paymentStatus = '',
  });

  BookingModel copyWith({BookingStatus? status, String? userId}) {
    return BookingModel(
      bookingCode: bookingCode,
      stay: stay,
      room: room,
      checkIn: checkIn,
      checkOut: checkOut,
      nights: nights,
      guestCount: guestCount,
      guestName: guestName,
      cnicNumber: cnicNumber,
      guestPhone: guestPhone,
      roomSubtotal: roomSubtotal,
      serviceFee: serviceFee,
      studentDiscount: studentDiscount,
      promoDiscount: promoDiscount,
      totalAmount: totalAmount,
      paymentMethod: paymentMethod,
      status: status ?? this.status,
      bookingDate: bookingDate,
      qrCodeData: qrCodeData,
      splitShares: splitShares,
      userId: userId ?? this.userId,
      reviewSubmitted: reviewSubmitted,
      paymentStatus: paymentStatus,
    );
  }

  factory BookingModel.fromMap(Map<String, dynamic> map) {
    final statusValue = map['status'];
    final statusIndex = statusValue is int
        ? statusValue
        : BookingStatus.values.indexWhere(
            (status) => status.name == statusValue?.toString(),
          );
    final safeStatusIndex = statusIndex
        .clamp(0, BookingStatus.values.length - 1)
        .toInt();

    return BookingModel(
      bookingCode: map['bookingCode']?.toString() ?? '',
      stay: StayModel.fromMap(
        Map<String, dynamic>.from(map['stay'] as Map? ?? const {}),
      ),
      room: RoomOption.fromMap(
        Map<String, dynamic>.from(map['room'] as Map? ?? const {}),
      ),
      checkIn: _parseDate(map['checkIn']),
      checkOut: _parseDate(map['checkOut']),
      nights: (map['nights'] as num?)?.toInt() ?? 1,
      guestCount: (map['guestCount'] as num?)?.toInt() ?? 1,
      guestName: map['guestName']?.toString() ?? '',
      cnicNumber: map['cnicNumber']?.toString() ?? '',
      guestPhone: map['guestPhone']?.toString() ?? '',
      roomSubtotal: (map['roomSubtotal'] as num?)?.toDouble() ?? 0,
      serviceFee: (map['serviceFee'] as num?)?.toDouble() ?? 0,
      studentDiscount: (map['studentDiscount'] as num?)?.toDouble() ?? 0,
      promoDiscount: (map['promoDiscount'] as num?)?.toDouble() ?? 0,
      totalAmount: (map['totalAmount'] as num?)?.toDouble() ?? 0,
      paymentMethod: map['paymentMethod']?.toString() ?? '',
      status: BookingStatus.values[safeStatusIndex],
      bookingDate: _parseDate(map['bookingDate']),
      qrCodeData: map['qrCodeData']?.toString() ?? '',
      splitShares:
          (map['splitShares'] as List?)
              ?.whereType<Map>()
              .map(
                (share) => SplitShare.fromMap(Map<String, dynamic>.from(share)),
              )
              .toList() ??
          const [],
      userId: map['userId']?.toString() ?? '',
      reviewSubmitted: map['reviewSubmitted'] == true,
      paymentStatus: map['paymentStatus']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'bookingCode': bookingCode,
      'stay': stay.toMap(),
      'room': room.toMap(),
      'checkIn': checkIn,
      'checkOut': checkOut,
      'nights': nights,
      'guestCount': guestCount,
      'guestName': guestName,
      'cnicNumber': cnicNumber,
      'guestPhone': guestPhone,
      'roomSubtotal': roomSubtotal,
      'serviceFee': serviceFee,
      'studentDiscount': studentDiscount,
      'promoDiscount': promoDiscount,
      'totalAmount': totalAmount,
      'paymentMethod': paymentMethod,
      'status': status.name,
      'bookingDate': bookingDate,
      'qrCodeData': qrCodeData,
      'splitShares': splitShares.map((share) => share.toMap()).toList(),
      'userId': userId,
      'reviewSubmitted': reviewSubmitted,
      'paymentStatus': paymentStatus,
    };
  }
}

DateTime _parseDate(dynamic value) {
  if (value is DateTime) return value;
  if (value != null) {
    try {
      return (value as dynamic).toDate() as DateTime;
    } catch (_) {
      return DateTime.tryParse(value.toString()) ?? DateTime.now();
    }
  }
  return DateTime.now();
}
