import 'package:flutter/material.dart';

import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/database_service.dart';
import '../../widgets/data_panel.dart';

String studentStatusLabel(StudentVerificationStatus status) => switch (status) {
  StudentVerificationStatus.none => 'Apply for the verified student rate',
  StudentVerificationStatus.pending => 'Waiting for review',
  StudentVerificationStatus.verified => 'Verified student',
  StudentVerificationStatus.rejected => 'Request declined',
};

class StudentVerificationScreen extends StatefulWidget {
  const StudentVerificationScreen({super.key});

  @override
  State<StudentVerificationScreen> createState() =>
      _StudentVerificationScreenState();
}

class _StudentVerificationScreenState extends State<StudentVerificationScreen> {
  final _form = GlobalKey<FormState>();
  final _university = TextEditingController();
  final _email = TextEditingController();
  final _studentId = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _university.dispose();
    _email.dispose();
    _studentId.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await DatabaseService().perform('submitVerification', {
        'university': _university.text.trim(),
        'studentEmail': _email.text.trim(),
        'idNumber': _studentId.text.trim(),
      });
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) showOperationError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthService();
    return Scaffold(
      appBar: AppBar(title: const Text('Student verification')),
      body: ListenableBuilder(
        listenable: auth,
        builder: (context, _) {
          final status = auth.currentUser?.studentStatus;
          if (status == null) return const SizedBox.shrink();
          return Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  studentStatusLabel(status),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                if (status == StudentVerificationStatus.verified)
                  const Text(
                    'A 10% room discount applies to stays of three nights or more.',
                  )
                else if (status == StudentVerificationStatus.pending)
                  const Text(
                    'BookMe will notify you after reviewing your institutional details.',
                  )
                else ...[
                  const Text(
                    'Send your institutional details for BookMe to review.',
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _university,
                    enabled: !_busy,
                    maxLength: 160,
                    decoration: const InputDecoration(
                      labelText: 'University or institution',
                    ),
                    validator: (value) => value!.trim().isEmpty
                        ? 'Enter your institution.'
                        : null,
                  ),
                  TextFormField(
                    controller: _email,
                    enabled: !_busy,
                    maxLength: 180,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Institutional email',
                    ),
                    validator: (value) =>
                        RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                            .hasMatch(value!.trim())
                        ? null
                        : 'Enter an institutional email address.',
                  ),
                  TextFormField(
                    controller: _studentId,
                    enabled: !_busy,
                    maxLength: 100,
                    decoration: const InputDecoration(labelText: 'Student ID'),
                    validator: (value) =>
                        value!.trim().isEmpty ? 'Enter your student ID.' : null,
                  ),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: Text(_busy ? 'Submitting…' : 'Submit for review'),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
