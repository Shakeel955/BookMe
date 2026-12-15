import 'package:flutter/material.dart';

import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../widgets/data_panel.dart';
import 'student_verification_screen.dart';

class ProfileScreen extends StatelessWidget {
  final ValueChanged<bool> onToggleHostMode;
  const ProfileScreen({super.key, required this.onToggleHostMode});

  Future<void> _verifyEmail(BuildContext context, AuthService auth) async {
    try {
      await auth.sendEmailVerification();
      if (!context.mounted) return;
      final check = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Check your email'),
          content: const Text(
            'Open the verification link sent to your inbox, then check your status here.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Later'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Check status'),
            ),
          ],
        ),
      );
      if (check == true && context.mounted) await _refreshEmail(context, auth);
    } catch (error) {
      if (context.mounted) showOperationError(context, error);
    }
  }

  Future<void> _refreshEmail(BuildContext context, AuthService auth) async {
    try {
      final verified = await auth.refreshEmailVerification();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            verified ? 'Email verified.' : 'Open the link in your inbox first.',
          ),
        ),
      );
    } catch (error) {
      if (context.mounted) showOperationError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthService();
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        final user = auth.currentUser;
        if (user == null) return const SizedBox.shrink();
        return Scaffold(
          appBar: AppBar(title: const Text('Your profile')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
            children: [
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.person_outline),
                  ),
                  title: Text(user.name),
                  subtitle: Text(
                    [
                      user.email,
                      user.phone,
                    ].where((value) => value.isNotEmpty).join('\n'),
                  ),
                  trailing: IconButton(
                    tooltip: 'Edit profile',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => _EditProfileScreen(user: user),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (!auth.isEmailVerified)
                ListTile(
                  leading: const Icon(Icons.mark_email_unread_outlined),
                  title: const Text('Verify your email'),
                  subtitle: const Text('Send a verification link'),
                  trailing: IconButton(
                    tooltip: 'Check verification status',
                    icon: const Icon(Icons.refresh),
                    onPressed: () => _refreshEmail(context, auth),
                  ),
                  onTap: () => _verifyEmail(context, auth),
                ),
              ListTile(
                leading: const Icon(Icons.school_outlined),
                title: const Text('Student verification'),
                subtitle: Text(studentStatusLabel(user.studentStatus)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const StudentVerificationScreen(),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.apartment_outlined),
                title: const Text('Host dashboard'),
                subtitle: const Text(
                  'Submit a property or manage guest arrivals',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => onToggleHostMode(true),
              ),
              ListTile(
                leading: const Icon(Icons.lock_reset),
                title: const Text('Send password reset link'),
                subtitle: Text(user.email),
                onTap: () async {
                  try {
                    await auth.sendPasswordResetEmail(user.email);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Check your inbox for a reset link.'),
                        ),
                      );
                    }
                  } catch (error) {
                    if (context.mounted) showOperationError(context, error);
                  }
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Sign out'),
                onTap: () async {
                  try {
                    await auth.signOut();
                  } catch (error) {
                    if (context.mounted) showOperationError(context, error);
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _EditProfileScreen extends StatefulWidget {
  final UserModel user;
  const _EditProfileScreen({required this.user});

  @override
  State<_EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<_EditProfileScreen> {
  late final _name = TextEditingController(text: widget.user.name);
  late final _phone = TextEditingController(text: widget.user.phone);
  final _form = GlobalKey<FormState>();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await AuthService().updateProfile(
        name: _name.text.trim(),
        phone: _phone.text.trim(),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) showOperationError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              enabled: !_busy,
              maxLength: 100,
              decoration: const InputDecoration(labelText: 'Full name'),
              validator: (value) =>
                  value!.trim().isEmpty ? 'Enter your name.' : null,
            ),
            TextFormField(
              controller: _phone,
              enabled: !_busy,
              maxLength: 30,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone number'),
              validator: (value) {
                final trimmed = value!.trim();
                final digits = trimmed.replaceAll(RegExp(r'\D'), '');
                return trimmed.isEmpty ||
                        (digits.length >= 7 && digits.length <= 15)
                    ? null
                    : 'Enter a valid phone number.';
              },
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Saving…' : 'Save changes'),
            ),
          ],
        ),
      ),
    );
  }
}
