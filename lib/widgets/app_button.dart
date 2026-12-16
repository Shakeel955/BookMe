import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum AppButtonStyle { primary, secondary, text }

/// The one button style used across the app, with a loading state.
class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final AppButtonStyle style;
  final bool loading;
  final IconData? icon;
  final bool expand;

  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.style = AppButtonStyle.primary,
    this.loading = false,
    this.icon,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final action = loading ? null : onPressed;
    final child = loading
        ? SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: style == AppButtonStyle.primary
                  ? Theme.of(context).colorScheme.onPrimary
                  : null,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20),
                const SizedBox(width: AppSpacing.sm),
              ],
              Flexible(child: Text(label, textAlign: TextAlign.center)),
            ],
          );
    final button = switch (style) {
      AppButtonStyle.primary => FilledButton(onPressed: action, child: child),
      AppButtonStyle.secondary => OutlinedButton(
        onPressed: action,
        child: child,
      ),
      AppButtonStyle.text => TextButton(onPressed: action, child: child),
    };
    return Semantics(
      label: loading ? '$label, please wait' : null,
      child: expand ? SizedBox(width: double.infinity, child: button) : button,
    );
  }
}
