import 'package:flutter/material.dart';

import '../models/booking_model.dart';
import '../theme/app_theme.dart';

enum StatusTone { success, warning, info, danger, neutral }

/// Coloured status pill for bookings and listings. Always shows text, so
/// colour is never the only signal.
class StatusChip extends StatelessWidget {
  final String label;
  final StatusTone tone;
  const StatusChip({super.key, required this.label, required this.tone});

  factory StatusChip.booking(BookingStatus status, {Key? key}) => StatusChip(
    key: key,
    label: bookingStatusLabel(status),
    tone: switch (status) {
      BookingStatus.confirmed => StatusTone.info,
      BookingStatus.checkedIn => StatusTone.success,
      BookingStatus.completed => StatusTone.neutral,
      BookingStatus.cancelled => StatusTone.danger,
      BookingStatus.noShow => StatusTone.warning,
    },
  );

  factory StatusChip.listing(String approval, {Key? key}) => StatusChip(
    key: key,
    label: switch (approval) {
      'published' => 'Published',
      'pending' => 'Pending review',
      'rejected' => 'Rejected',
      'archived' => 'Archived',
      _ => approval,
    },
    tone: switch (approval) {
      'published' => StatusTone.success,
      'pending' => StatusTone.warning,
      'rejected' => StatusTone.danger,
      _ => StatusTone.neutral,
    },
  );

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;
    final (background, foreground) = switch (tone) {
      StatusTone.success => (palette.successContainer, palette.success),
      StatusTone.warning => (palette.warningContainer, palette.warning),
      StatusTone.info => (palette.infoContainer, palette.info),
      StatusTone.danger => (scheme.errorContainer, scheme.onErrorContainer),
      StatusTone.neutral => (palette.surfaceAlt, palette.muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs + 1,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.full,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: foreground),
      ),
    );
  }
}
