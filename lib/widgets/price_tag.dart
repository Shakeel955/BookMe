import 'package:flutter/material.dart';

import '../utils/booking_dates.dart';

/// "PKR 4,500 / night".
class PriceTag extends StatelessWidget {
  final num amount;
  final String suffix;
  final bool large;
  const PriceTag({
    super.key,
    required this.amount,
    this.suffix = '/ night',
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: rupees(amount),
            style:
                (large
                        ? theme.textTheme.titleLarge
                        : theme.textTheme.titleMedium)
                    ?.copyWith(color: theme.colorScheme.primary),
          ),
          if (suffix.isNotEmpty)
            TextSpan(text: ' $suffix', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
