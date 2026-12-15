import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../models/booking_model.dart';
import 'write_review_screen.dart';

class TripDetailScreen extends StatefulWidget {
  final BookingModel booking;

  const TripDetailScreen({super.key, required this.booking});

  @override
  State<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends State<TripDetailScreen> {
  void _cancelBooking() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Booking?'),
        content: const Text(
          'Flexible policy active: Full refund of PKR 7,250 will be returned to your JazzCash account within 3 working days.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Keep Booking'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error),
            onPressed: () {
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Booking cancelled successfully. Refund initiated.',
                  ),
                ),
              );
              Navigator.of(context).pop();
            },
            child: const Text('Confirm Cancel'),
          ),
        ],
      ),
    );
  }

  void _changeDates() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Date change request sent to host for approval.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;
    final isUpcoming =
        booking.status == BookingStatus.confirmed ||
        booking.status == BookingStatus.pending;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: Text('Trip Details (${booking.bookingCode})')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // QR Code Ticket Box
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isUpcoming
                                  ? AppTheme.primaryLight
                                  : AppTheme.border,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isUpcoming ? 'UPCOMING TRIP' : 'COMPLETED',
                              style: TextStyle(
                                color: isUpcoming
                                    ? AppTheme.primaryDark
                                    : AppTheme.textSecondary,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          Text(
                            booking.bookingCode,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 20),
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.network(
                              booking.stay.photos.first,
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
                                  booking.stay.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${booking.stay.area}, ${booking.stay.city}',
                                  style: const TextStyle(
                                    color: AppTheme.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  booking.room.name,
                                  style: const TextStyle(
                                    color: AppTheme.primary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.background,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppTheme.border),
                        ),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.qr_code_2_rounded,
                              size: 120,
                              color: AppTheme.secondary,
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Show this QR Code at Hostel Reception for Check-in',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppTheme.textSecondary,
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

              // Action Buttons Row
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Calling Hostel Warden at +92 300 9876543...',
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.phone_in_talk_rounded, size: 18),
                      label: const Text('Call Hostel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Opening Google Maps directions...'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.directions_rounded, size: 18),
                      label: const Text('Directions'),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Booking Specs
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      _buildRow('Guest Name', booking.guestName),
                      _buildRow('CNIC Number', booking.cnicNumber),
                      _buildRow(
                        'Check-in Date',
                        '${booking.checkIn.day}/${booking.checkIn.month}/${booking.checkIn.year} (2:00 PM)',
                      ),
                      _buildRow(
                        'Check-out Date',
                        '${booking.checkOut.day}/${booking.checkOut.month}/${booking.checkOut.year} (12:00 PM)',
                      ),
                      _buildRow('Payment Method', booking.paymentMethod),
                      const Divider(height: 20),
                      _buildRow(
                        'Total Paid',
                        'PKR ${booking.totalAmount.toInt()}',
                        isBold: true,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Manage Trip Actions (Modify / Cancel / Review)
              if (isUpcoming) ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _changeDates,
                        child: const Text('Change Dates'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.error,
                          side: const BorderSide(color: AppTheme.error),
                        ),
                        onPressed: _cancelBooking,
                        child: const Text('Cancel Booking'),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => WriteReviewScreen(booking: booking),
                        ),
                      );
                    },
                    icon: const Icon(Icons.rate_review_rounded),
                    label: const Text('Write a Stay Review'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRow(String title, String val, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
          Text(
            val,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: isBold ? AppTheme.primary : AppTheme.textPrimary,
              fontSize: isBold ? 15 : 13,
            ),
          ),
        ],
      ),
    );
  }
}
