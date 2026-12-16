import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
import '../../services/auth_service.dart';
import '../../widgets/bookme_logo.dart';

enum _AuthMode { signIn, signUp, reset, admin }

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  _AuthMode _mode = _AuthMode.signIn;
  bool _busy = false;
  String? _message;
  bool _sentReset = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _changeMode(_AuthMode mode) {
    setState(() {
      _mode = mode;
      _password.clear();
      _message = null;
      _sentReset = false;
    });
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _message = null;
      _sentReset = false;
    });
    final auth = AuthService();
    final email = _email.text.trim();
    try {
      switch (_mode) {
        case _AuthMode.signUp:
          await auth.signUp(
            name: _name.text.trim(),
            email: email,
            phone: _phone.text.trim(),
            password: _password.text,
          );
        case _AuthMode.reset:
          await auth.sendPasswordResetEmail(email);
          if (mounted) setState(() => _sentReset = true);
        case _AuthMode.signIn:
        case _AuthMode.admin:
          await auth.signIn(
            email,
            _password.text,
            requireAdmin: _mode == _AuthMode.admin,
          );
      }
    } on AccountException catch (error) {
      if (mounted) setState(() => _message = error.message);
    } catch (_) {
      if (mounted) setState(() => _message = 'Could not connect. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_mode) {
      _AuthMode.signIn => 'Sign in',
      _AuthMode.signUp => 'Create account',
      _AuthMode.reset => 'Reset password',
      _AuthMode.admin => 'Admin sign in',
    };
    final message = _message ?? AuthService().restoreError;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: AutofillGroup(
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        decoration: BoxDecoration(
                          borderRadius: AppRadius.large,
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [AppColors.primary, AppColors.primaryDark],
                          ),
                        ),
                        child: Column(
                          children: [
                            const BookMeLogo(size: 64),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'Hostels, hotels and guest houses',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Semantics(
                        header: true,
                        child: Text(
                          title,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      if (_mode == _AuthMode.signUp) ...[
                        AppTextField(
                          controller: _name,
                          enabled: !_busy,
                          autofillHints: const [AutofillHints.name],
                          maxLength: 100,
                          label: 'Full name',
                          prefixIcon: Icons.person_outline,
                          validator: (value) =>
                              value!.trim().isEmpty ? 'Enter your name.' : null,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppTextField(
                          controller: _phone,
                          enabled: !_busy,
                          autofillHints: const [AutofillHints.telephoneNumber],
                          keyboardType: TextInputType.phone,
                          maxLength: 30,
                          label: 'Phone number',
                          prefixIcon: Icons.phone_outlined,
                          validator: (value) =>
                              value!.replaceAll(RegExp(r'\D'), '').length < 7
                              ? 'Enter a phone number.'
                              : null,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      AppTextField(
                        controller: _email,
                        enabled: !_busy,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        label: 'Email',
                        prefixIcon: Icons.mail_outline,
                        validator: (value) =>
                            RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                .hasMatch(value!.trim())
                            ? null
                            : 'Enter a valid email address.',
                      ),
                      if (_mode != _AuthMode.reset) ...[
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                          controller: _password,
                          enabled: !_busy,
                          password: true,
                          label: 'Password',
                          prefixIcon: Icons.lock_outline,
                          autofillHints: [
                            _mode == _AuthMode.signUp
                                ? AutofillHints.newPassword
                                : AutofillHints.password,
                          ],
                          validator: (value) {
                            if (value!.isEmpty) return 'Enter your password.';
                            if (_mode == _AuthMode.signUp && value.length < 8) {
                              return 'Use at least 8 characters.';
                            }
                            return null;
                          },
                        ),
                      ],
                      if (message != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          message,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      if (_sentReset) ...[
                        const SizedBox(height: 12),
                        const Text(
                          'If that address has an account, check its inbox for a reset link.',
                        ),
                      ],
                      const SizedBox(height: 20),
                      AppButton(
                        loading: _busy,
                        onPressed: _submit,
                        label: _mode == _AuthMode.reset
                            ? 'Send reset link'
                            : title,
                      ),
                      if (_mode == _AuthMode.signIn) ...[
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => _changeMode(_AuthMode.signUp),
                          child: const Text('Create a customer account'),
                        ),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => _changeMode(_AuthMode.reset),
                          child: const Text('Forgot password?'),
                        ),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => _changeMode(_AuthMode.admin),
                          child: const Text('Admin sign in'),
                        ),
                      ] else
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => _changeMode(_AuthMode.signIn),
                          child: const Text('Back to sign in'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
