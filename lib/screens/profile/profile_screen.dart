import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/user_model.dart';
import '../../services/account_repository.dart';
import '../../services/auth_service.dart';
import '../../services/database_service.dart' show BookingServiceException;
import '../../theme/app_theme.dart';
import '../../theme/theme_controller.dart';
import '../../utils/app_info.dart';
import '../../widgets/data_panel.dart';
import 'student_verification_screen.dart';

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  if (parts.isEmpty) return '?';
  final first = parts.first.characters.first;
  final last = parts.length > 1 ? parts.last.characters.first : '';
  return (first + last).toUpperCase();
}

/// Light / Dark / System switch, remembered on this device.
class _AppearanceTile extends StatelessWidget {
  const _AppearanceTile();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Appearance', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.md),
            ValueListenableBuilder<ThemeMode>(
              valueListenable: ThemeController.instance,
              builder: (context, mode, _) => SizedBox(
                width: double.infinity,
                child: SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.light,
                      icon: Icon(Icons.light_mode_outlined),
                      label: Text('Light'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      icon: Icon(Icons.dark_mode_outlined),
                      label: Text('Dark'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.system,
                      icon: Icon(Icons.brightness_auto_outlined),
                      label: Text('System'),
                    ),
                  ],
                  selected: {mode},
                  onSelectionChanged: (selection) =>
                      ThemeController.instance.select(selection.first),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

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

  Future<void> _open(BuildContext context, Uri? uri, String missing) async {
    try {
      if (uri == null) throw BookingServiceException(missing);
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw BookingServiceException(missing);
      }
    } catch (error) {
      if (context.mounted) showOperationError(context, error);
    }
  }

  Future<void> _deleteAccount(BuildContext context, AuthService auth) async {
    final password = await showDialog<String>(
      context: context,
      builder: (_) => const _DeleteAccountDialog(),
    );
    if (password == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(content: Text('Deleting your account…')),
    );
    try {
      await AccountRepository().deleteAccount(password);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Your account was deleted.')),
        );
    } catch (error) {
      messenger.hideCurrentSnackBar();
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
                  leading: CircleAvatar(
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .primaryContainer,
                    foregroundColor: Theme.of(context)
                        .colorScheme
                        .onPrimaryContainer,
                    child: Text(_initials(user.name)),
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
              const _AppearanceTile(),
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
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('Privacy policy'),
                trailing: const Icon(Icons.open_in_new),
                onTap: () => _open(
                  context,
                  privacyPolicyUri(),
                  'The privacy policy link is not available in this build.',
                ),
              ),
              ListTile(
                leading: const Icon(Icons.mail_outline),
                title: const Text('Contact support'),
                subtitle: const Text(supportEmail),
                onTap: () => _open(
                  context,
                  Uri(scheme: 'mailto', path: supportEmail),
                  'No email app is available. Write to $supportEmail.',
                ),
              ),
              ListTile(
                leading: Icon(
                  Icons.delete_forever_outlined,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: Text(
                  'Delete account',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                subtitle: const Text(
                  'Permanently remove your account and data',
                ),
                onTap: () => _deleteAccount(context, auth),
              ),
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

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _hidden = true;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delete your account?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'This cannot be undone. Your upcoming reservations are cancelled, '
            'your listings are archived, your saved stays and notifications '
            'are deleted, and your name and phone are removed from past '
            'bookings. Enter your password to confirm.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            obscureText: _hidden,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Password',
              suffixIcon: IconButton(
                tooltip: _hidden ? 'Show password' : 'Hide password',
                icon: Icon(_hidden ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _hidden = !_hidden),
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Keep my account'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: _password.text.isEmpty
              ? null
              : () => Navigator.of(context).pop(_password.text),
          child: const Text('Delete account'),
        ),
      ],
    );
  }
}
