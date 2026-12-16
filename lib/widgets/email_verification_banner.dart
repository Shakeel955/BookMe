import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import 'data_panel.dart';

/// Shown while the signed-in account has not verified its email address:
/// booking, listing a property and student verification all require it.
class EmailVerificationBanner extends StatefulWidget {
  const EmailVerificationBanner({super.key});

  @override
  State<EmailVerificationBanner> createState() =>
      _EmailVerificationBannerState();
}

class _EmailVerificationBannerState extends State<EmailVerificationBanner> {
  bool _busy = false;

  Future<void> _run(Future<String> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final message = await action();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (error) {
      if (mounted) showOperationError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthService();
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        if (auth.currentUser == null || auth.isAdmin || auth.isEmailVerified) {
          return const SizedBox.shrink();
        }
        final scheme = Theme.of(context).colorScheme;
        return Material(
          color: scheme.tertiaryContainer,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  Icon(
                    Icons.mark_email_unread_outlined,
                    color: scheme.onTertiaryContainer,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Verify your email to book stays or list a property.',
                      style: TextStyle(color: scheme.onTertiaryContainer),
                    ),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => _run(() async {
                            await auth.sendEmailVerification();
                            return 'Verification email sent. Check your inbox.';
                          }),
                    child: const Text('Resend'),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => _run(() async {
                            final verified = await auth
                                .refreshEmailVerification();
                            return verified
                                ? 'Email verified.'
                                : 'Open the link in your inbox first.';
                          }),
                    child: const Text("I've verified"),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
