import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../models/booking_model.dart';
import '../../services/database_service.dart';
import 'split_payment_screen.dart';
import 'booking_success_screen.dart';

class PaymentMethodScreen extends StatefulWidget {
  final BookingModel booking;

  const PaymentMethodScreen({super.key, required this.booking});

  @override
  State<PaymentMethodScreen> createState() => _PaymentMethodScreenState();
}

class _PaymentMethodScreenState extends State<PaymentMethodScreen> {
  String _selectedMethod = 'JazzCash';
  final _phoneController = TextEditingController();
  final _cardNumberController = TextEditingController();
  final _expiryController = TextEditingController();
  final _cvvController = TextEditingController();
  final _otpController = TextEditingController();
  bool _isProcessing = false;
  bool _isSplitPayment = false;

  void _processPayment() async {
    final phoneDigits = _phoneController.text.replaceAll(RegExp(r'\D'), '');
    final cardDigits = _cardNumberController.text.replaceAll(RegExp(r'\D'), '');
    if ((_selectedMethod == 'JazzCash' || _selectedMethod == 'Easypaisa') &&
        phoneDigits.length < 10) {
      _showError('Enter a valid mobile wallet number.');
      return;
    }
    if (_selectedMethod == 'Credit/Debit Card' &&
        (cardDigits.length < 16 ||
            _expiryController.text.trim().isEmpty ||
            _cvvController.text.trim().length < 3 ||
            _otpController.text.trim().length < 6)) {
      _showError('Complete the card and 6-digit bank code fields.');
      return;
    }

    setState(() => _isProcessing = true);

    final created = await DatabaseService().createBooking(
      widget.booking.copyWith(status: BookingStatus.confirmed),
    );

    if (!mounted) return;
    setState(() => _isProcessing = false);

    if (!created) {
      _showError(
        DatabaseService().lastError ??
            'The booking could not be saved. Please try again.',
      );
      return;
    }

    if (_isSplitPayment) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SplitPaymentScreen(booking: widget.booking),
        ),
      );
    } else {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => BookingSuccessScreen(
            booking: widget.booking.copyWith(status: BookingStatus.confirmed),
          ),
        ),
        (route) => false,
      );
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppTheme.error),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: const Text('Payment')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: RadioGroup<String>(
            groupValue: _selectedMethod,
            onChanged: (value) {
              if (value != null) setState(() => _selectedMethod = value);
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Amount banner
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.secondary,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'Total Amount Due',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Includes student discount & fee',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        'PKR ${widget.booking.totalAmount.toInt()}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                if (DatabaseService().isDemoMode)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Demo mode: no real payment is processed.',
                      style: TextStyle(
                        color: AppTheme.primaryDark,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),

                if (DatabaseService().isDemoMode) const SizedBox(height: 16),

                // Split Payment Toggle Option
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.amber.shade300),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.group_add_rounded,
                        color: AppTheme.accent,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text(
                              'Split Bill with Friends?',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              'Each friend pays their own part via SMS invite.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _isSplitPayment,
                        activeThumbColor: AppTheme.primary,
                        onChanged: (val) =>
                            setState(() => _isSplitPayment = val),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                const Text(
                  'Select Payment Method',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),

                _buildPaymentOptionCard(
                  id: 'JazzCash',
                  title: 'JazzCash Mobile Wallet',
                  subtitle: 'Pay instantly via JazzCash PIN prompt',
                  icon: Icons.account_balance_wallet_rounded,
                ),
                _buildPaymentOptionCard(
                  id: 'Easypaisa',
                  title: 'Easypaisa Mobile Wallet',
                  subtitle: 'Pay instantly via Easypaisa app / USSD',
                  icon: Icons.phone_android_rounded,
                ),
                _buildPaymentOptionCard(
                  id: 'Credit/Debit Card',
                  title: 'Credit / Debit Card',
                  subtitle: 'Visa, Mastercard, PayPak (3-D Secure)',
                  icon: Icons.credit_card_rounded,
                ),

                const SizedBox(height: 20),

                if (_selectedMethod == 'JazzCash' ||
                    _selectedMethod == 'Easypaisa') ...[
                  Text(
                    '$_selectedMethod Account Number',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      hintText: '0300 1234567',
                      prefixIcon: Icon(Icons.phone_outlined),
                      helperText:
                          'A payment PIN prompt will be sent to your phone.',
                    ),
                  ),
                ] else ...[
                  const Text(
                    'Card Number',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _cardNumberController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      hintText: '4532 0000 0000 0000',
                      prefixIcon: Icon(Icons.credit_card_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _expiryController,
                          decoration: const InputDecoration(
                            hintText: 'MM/YY (12/28)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _cvvController,
                          obscureText: true,
                          decoration: const InputDecoration(
                            hintText: 'CVV (123)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Bank 6-Digit OTP',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      hintText: '6-digit bank code',
                      prefixIcon: Icon(Icons.lock_clock_outlined),
                    ),
                  ),
                ],

                const SizedBox(height: 32),

                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isProcessing ? null : _processPayment,
                    child: _isProcessing
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : Text(
                            _isSplitPayment
                                ? 'Proceed to Split Shares'
                                : 'Pay PKR ${widget.booking.totalAmount.toInt()} Now',
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentOptionCard({
    required String id,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final isSelected = _selectedMethod == id;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: isSelected ? AppTheme.primary : AppTheme.border,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => _selectedMethod = id),
          child: Padding(
            padding: const EdgeInsets.all(14.0),
            child: Row(
              children: [
                Icon(
                  icon,
                  color: isSelected ? AppTheme.primary : AppTheme.textSecondary,
                  size: 28,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Radio<String>(
                  value: id,
                  fillColor: WidgetStatePropertyAll(AppTheme.primary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
