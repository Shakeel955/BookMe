import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../models/booking_model.dart';
import 'booking_success_screen.dart';

class SplitPaymentScreen extends StatefulWidget {
  final BookingModel booking;

  const SplitPaymentScreen({super.key, required this.booking});

  @override
  State<SplitPaymentScreen> createState() => _SplitPaymentScreenState();
}

class _SplitPaymentScreenState extends State<SplitPaymentScreen> {
  int _friendCount = 2; // 2 friends sharing = 3 total people
  late List<SplitShare> _shares;

  @override
  void initState() {
    super.initState();
    _recalculateShares();
  }

  void _recalculateShares() {
    final totalPeople = _friendCount + 1; // including current user
    final shareAmount = (widget.booking.totalAmount / totalPeople)
        .ceilToDouble();

    _shares = [
      SplitShare(
        personName: 'You (${widget.booking.guestName})',
        phone: widget.booking.guestPhone,
        amount: shareAmount,
        isPaid: true,
      ),
      SplitShare(
        personName: 'Hamza Khan',
        phone: '+92 301 9876543',
        amount: shareAmount,
        isPaid: true,
      ),
      if (_friendCount >= 2)
        SplitShare(
          personName: 'Usman Chaudhry',
          phone: '+92 333 5554433',
          amount: shareAmount,
          isPaid: false,
        ),
      if (_friendCount >= 3)
        SplitShare(
          personName: 'Saad Ali',
          phone: '+92 345 1122334',
          amount: shareAmount,
          isPaid: false,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final paidSharesCount = _shares.where((s) => s.isPaid).length;
    final isFullyPaid = paidSharesCount == _shares.length;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: const Text('Split Bill with Friends')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Banner info
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.primaryLight,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppTheme.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.group_rounded,
                      color: AppTheme.primary,
                      size: 32,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'Split Booking Held for 24 Hours',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: AppTheme.primaryDark,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Each friend receives an SMS invite link to pay their share.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Total Amount & Split Count selector
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total Booking Cost',
                            style: TextStyle(
                              color: AppTheme.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'PKR ${widget.booking.totalAmount.toInt()}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                              color: AppTheme.primary,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Number of Friends Sharing',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: _friendCount > 1
                                    ? () {
                                        setState(() {
                                          _friendCount--;
                                          _recalculateShares();
                                        });
                                      }
                                    : null,
                              ),
                              Text(
                                '$_friendCount Friends',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline),
                                onPressed: _friendCount < 3
                                    ? () {
                                        setState(() {
                                          _friendCount++;
                                          _recalculateShares();
                                        });
                                      }
                                    : null,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Live Status Tracker List
              const Text(
                'Share Breakdown & Live Status',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              ..._shares.map(
                (share) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: share.isPaid
                            ? AppTheme.primaryLight
                            : Colors.amber.shade100,
                        child: Icon(
                          share.isPaid
                              ? Icons.check_rounded
                              : Icons.hourglass_top_rounded,
                          color: share.isPaid
                              ? AppTheme.primary
                              : Colors.amber.shade900,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              share.personName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              share.phone,
                              style: const TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'PKR ${share.amount.toInt()}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            share.isPaid ? 'PAID ✓' : 'PENDING',
                            style: TextStyle(
                              color: share.isPaid
                                  ? AppTheme.primary
                                  : Colors.amber.shade900,
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                            ),
                          ),
                        ],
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
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(
                        builder: (_) =>
                            BookingSuccessScreen(booking: widget.booking),
                      ),
                      (route) => false,
                    );
                  },
                  child: Text(
                    isFullyPaid
                        ? 'Confirm & Get Pass'
                        : 'Send Invite Reminders & Confirm',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
