import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A number with a caption, used at the top of the dashboards.
class StatTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const StatTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Semantics(
        label: '$label: $value',
        excludeSemantics: true,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(height: AppSpacing.sm),
                Text(value, style: theme.textTheme.headlineSmall),
                Text(label, style: theme.textTheme.bodySmall, maxLines: 2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
