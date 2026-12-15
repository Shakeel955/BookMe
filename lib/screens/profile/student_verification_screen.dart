import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../models/user_model.dart';
import '../../data/dummy_data.dart';
import '../../services/database_service.dart';

class StudentVerificationScreen extends StatefulWidget {
  const StudentVerificationScreen({super.key});

  @override
  State<StudentVerificationScreen> createState() =>
      _StudentVerificationScreenState();
}

class _StudentVerificationScreenState extends State<StudentVerificationScreen> {
  final _univController = TextEditingController(text: 'NUST Islamabad');
  final _studentIdController = TextEditingController(
    text: 'NUST-2024-BSCS-0941',
  );
  bool _imageUploaded = true;
  bool _isSubmitting = false;

  void _submitVerification() async {
    setState(() => _isSubmitting = true);

    await DatabaseService().submitStudentVerification(
      userId: DummyData.currentUser.id,
      university: _univController.text.trim(),
      idNumber: _studentIdController.text.trim(),
    );

    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      DummyData.currentUser = DummyData.currentUser.copyWith(
        studentStatus: StudentVerificationStatus.verified,
      );
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Student ID verified! 10% discount is now active.'),
        backgroundColor: AppTheme.success,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final status = DummyData.currentUser.studentStatus;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: const Text('Verify Student ID')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppTheme.primaryDark, AppTheme.primary],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.school_rounded,
                      color: Colors.white,
                      size: 36,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'Unlock 10% Student Discount',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Applies automatically to stays of 3 nights or more in Islamabad & Rawalpindi.',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              if (status == StudentVerificationStatus.verified) ...[
                Card(
                  color: AppTheme.primaryLight,
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      children: const [
                        Icon(
                          Icons.verified_user_rounded,
                          color: AppTheme.primary,
                          size: 64,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Student ID Verified! 🎓',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryDark,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Your student status at NUST Islamabad is active. Enjoy 10% discount on all eligible hostel bookings.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ] else ...[
                const Text(
                  'University Name',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _univController,
                  decoration: const InputDecoration(
                    hintText: 'e.g. NUST, FAST, COMSATS, QAU',
                    prefixIcon: Icon(Icons.account_balance_rounded),
                  ),
                ),
                const SizedBox(height: 16),

                const Text(
                  'Student ID / Registration Roll No',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _studentIdController,
                  decoration: const InputDecoration(
                    hintText: 'e.g. 2024-BSCS-0941',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                ),
                const SizedBox(height: 20),

                const Text(
                  'Upload Student Card Photo',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),

                GestureDetector(
                  onTap: () => setState(() => _imageUploaded = true),
                  child: Container(
                    height: 150,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _imageUploaded
                            ? AppTheme.primary
                            : AppTheme.border,
                        width: _imageUploaded ? 2 : 1,
                      ),
                    ),
                    child: _imageUploaded
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: const [
                              Icon(
                                Icons.check_circle_rounded,
                                color: AppTheme.primary,
                                size: 48,
                              ),
                              SizedBox(height: 8),
                              Text(
                                'Student_Card_Front.jpg attached',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primary,
                                ),
                              ),
                              Text(
                                'Tap to re-upload',
                                style: TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: const [
                              Icon(
                                Icons.cloud_upload_outlined,
                                size: 48,
                                color: AppTheme.textSecondary,
                              ),
                              SizedBox(height: 8),
                              Text(
                                'Tap to upload front side of Student ID Card',
                                style: TextStyle(color: AppTheme.textSecondary),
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
                    onPressed: _isSubmitting ? null : _submitVerification,
                    child: _isSubmitting
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text('Submit Verification Request'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
