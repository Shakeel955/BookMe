import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Star rating pill: "★ 4.5 (12)". Shows "New" when nothing is rated yet.
class RatingBadge extends StatelessWidget {
  final double rating;
  final int count;
  const RatingBadge({super.key, required this.rating, required this.count});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = count == 0 ? 'New' : '${rating.toStringAsFixed(1)} ($count)';
    return Semantics(
      label: count == 0
          ? 'No reviews yet'
          : 'Rated ${rating.toStringAsFixed(1)} from $count reviews',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: context.palette.warningContainer,
          borderRadius: AppRadius.full,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.star_rounded, size: 16, color: context.palette.warning),
            const SizedBox(width: 2),
            Text(
              text,
              style: theme.textTheme.labelMedium?.copyWith(
                color: context.palette.warning,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
