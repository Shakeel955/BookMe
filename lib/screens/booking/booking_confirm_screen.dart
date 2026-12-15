import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../models/stay_model.dart';
import '../../models/booking_model.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../utils/booking_pricing.dart';
import 'payment_method_screen.dart';

class BookingConfirmScreen extends StatefulWidget {
  final StayModel stay;
  final RoomOption selectedRoom;

  const BookingConfirmScreen({
    super.key,
    required this.stay,
    required this.selectedRoom,
  });

  @override
  State<BookingConfirmScreen> createState() => _BookingConfirmScreenState();
}

class _BookingConfirmScreenState extends State<BookingConfirmScreen> {
  int _nights = 3;
  final int _guestCount = 1;
  final _nameController = TextEditingController(text: 'Ali Raza');
  final _cnicController = TextEditingController(text: '61101-1234567-1');
  final _phoneController = TextEditingController(text: '+92 300 1234567');
  final _promoController = TextEditingController();

  late final bool _isStudentVerified;
  double _promoDiscount = 0;
  String? _promoMessage;

  @override
  void initState() {
    super.initState();
    _isStudentVerified =
        AuthService().currentUser?.studentStatus ==
        StudentVerificationStatus.verified;
  }

  void _applyPromo() {
    if (_promoController.text.trim().toUpperCase() == 'FIRST500') {
      setState(() {
        _promoDiscount = 500;
        _promoMessage = 'FIRST500 applied (-PKR 500)!';
      });
    } else {
      setState(() {
        _promoDiscount = 0;
        _promoMessage = 'Invalid promo code';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final price = calculateBookingPrice(
      roomPrice: widget.selectedRoom.pricePerNight,
      nights: _nights,
      isStudentVerified: _isStudentVerified,
      promoDiscount: _promoDiscount,
    );

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: const Text('Confirm Booking')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Stay Summary Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14.0),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          widget.stay.photos.first,
                          width: 80,
                          height: 80,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.stay.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${widget.stay.area}, ${widget.stay.city}',
                              style: const TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              widget.selectedRoom.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppTheme.primary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Nights & Guests picker
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Duration of Stay',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: _nights > 1
                                    ? () => setState(() => _nights--)
                                    : null,
                              ),
                              Text(
                                '$_nights Nights',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline),
                                onPressed: _nights < 14
                                    ? () => setState(() => _nights++)
                                    : null,
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (_nights >= 3 && _isStudentVerified)
                        Container(
                          margin: const EdgeInsets.only(top: 8),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryLight,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: const [
                              Icon(
                                Icons.check_circle_rounded,
                                color: AppTheme.primary,
                                size: 18,
                              ),
                              SizedBox(width: 8),
                              Text(
                                '10% Student Discount Unlocked!',
                                style: TextStyle(
                                  color: AppTheme.primaryDark,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Guest Details Input
              const Text(
                'Guest Identification Details (Required)',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Pakistani hostels require verified CNIC information at check-in.',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 12),

              const Text(
                'Full Name',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(hintText: 'Full Name'),
              ),
              const SizedBox(height: 12),

              const Text(
                'CNIC Number',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _cnicController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  hintText: '61101-1234567-1',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
              ),
              const SizedBox(height: 12),

              const Text(
                'Phone Number',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  hintText: '+92 300 1234567',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),

              const SizedBox(height: 24),

              // Promo Code Input
              const Text(
                'Promo Voucher Code',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _promoController,
                      decoration: const InputDecoration(
                        hintText: 'Enter code (e.g. FIRST500)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: _applyPromo,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                    ),
                    child: const Text('Apply'),
                  ),
                ],
              ),
              if (_promoMessage != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6.0),
                  child: Text(
                    _promoMessage!,
                    style: TextStyle(
                      color: _promoDiscount > 0
                          ? AppTheme.primary
                          : AppTheme.error,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),

              const SizedBox(height: 24),

              // Price Breakdown Table
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Price Breakdown',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildPriceRow(
                        'Room Subtotal (${widget.selectedRoom.pricePerNight.toInt()} x $_nights nights)',
                        'PKR ${price.roomSubtotal.toInt()}',
                      ),
                      _buildPriceRow(
                        'BookMe Service Fee',
                        'PKR ${price.serviceFee.toInt()}',
                      ),
                      if (price.studentDiscount > 0)
                        _buildPriceRow(
                          'Student Discount (10% OFF)',
                          '- PKR ${price.studentDiscount.toInt()}',
                          isDiscount: true,
                        ),
                      if (_promoDiscount > 0)
                        _buildPriceRow(
                          'Promo Voucher Discount',
                          '- PKR ${_promoDiscount.toInt()}',
                          isDiscount: true,
                        ),
                      const Divider(height: 20),
                      _buildPriceRow(
                        'Total Amount',
                        'PKR ${price.total.toInt()}',
                        isTotal: true,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 32),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () {
                    final booking = BookingModel(
                      bookingCode:
                          'BM-${(1000 + (DateTime.now().millisecond % 9000))}',
                      stay: widget.stay,
                      room: widget.selectedRoom,
                      checkIn: DateTime.now().add(const Duration(days: 2)),
                      checkOut: DateTime.now().add(Duration(days: 2 + _nights)),
                      nights: _nights,
                      guestCount: _guestCount,
                      guestName: _nameController.text.isEmpty
                          ? 'Ali Raza'
                          : _nameController.text,
                      cnicNumber: _cnicController.text.isEmpty
                          ? '61101-1234567-1'
                          : _cnicController.text,
                      guestPhone: _phoneController.text.isEmpty
                          ? '+92 300 1234567'
                          : _phoneController.text,
                      roomSubtotal: price.roomSubtotal,
                      serviceFee: price.serviceFee,
                      studentDiscount: price.studentDiscount,
                      promoDiscount: _promoDiscount,
                      totalAmount: price.total,
                      paymentMethod: 'JazzCash',
                      status: BookingStatus.pending,
                      bookingDate: DateTime.now(),
                      qrCodeData: 'BOOKME-PASS-BM-CONFIRMED',
                    );

                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PaymentMethodScreen(booking: booking),
                      ),
                    );
                  },
                  child: const Text('Proceed to Select Payment Method'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPriceRow(
    String label,
    String value, {
    bool isDiscount = false,
    bool isTotal = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: isDiscount
                  ? AppTheme.primaryDark
                  : (isTotal ? AppTheme.textPrimary : AppTheme.textSecondary),
              fontWeight: (isTotal || isDiscount)
                  ? FontWeight.bold
                  : FontWeight.normal,
              fontSize: isTotal ? 16 : 13,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: isDiscount
                  ? AppTheme.primaryDark
                  : (isTotal ? AppTheme.primary : AppTheme.textPrimary),
              fontWeight: (isTotal || isDiscount)
                  ? FontWeight.bold
                  : FontWeight.w600,
              fontSize: isTotal ? 18 : 14,
            ),
          ),
        ],
      ),
    );
  }
}
