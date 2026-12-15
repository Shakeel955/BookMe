import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/stay_model.dart';
import '../../services/database_service.dart';
import '../../utils/booking_dates.dart';
import '../../widgets/data_panel.dart';
import '../../widgets/stay_card.dart';
import '../booking/booking_confirm_screen.dart';
import 'gallery_screen.dart';

class StayDetailScreen extends StatelessWidget {
  final StayModel stay;
  final bool allowReservation;
  const StayDetailScreen({
    super.key,
    required this.stay,
    this.allowReservation = true,
  });

  Future<void> _openDirections(BuildContext context) async {
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '${stay.address}, ${stay.city}',
    });
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw const BookingServiceException(
          'Could not open directions on this device.',
        );
      }
    } catch (error) {
      if (context.mounted) showOperationError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(stay.name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          if (stay.photos.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: StayPhoto(url: stay.photos.first, height: 220),
            ),
            TextButton.icon(
              icon: const Icon(Icons.photo_library_outlined),
              label: Text('View ${stay.photos.length} photos'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      GalleryScreen(photos: stay.photos, stayName: stay.name),
                ),
              ),
            ),
          ],
          Text(stay.name, style: theme.textTheme.headlineMedium),
          Text('${stay.type} · ${stay.area}, ${stay.city}'),
          if (stay.reviewCount > 0)
            Text(
              '★ ${stay.rating.toStringAsFixed(1)} from ${stay.reviewCount} reviews',
            ),
          if (stay.address.isNotEmpty)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.location_on_outlined),
              title: Text(stay.address),
              trailing: const Icon(Icons.open_in_new),
              onTap: () => _openDirections(context),
            ),
          if (stay.description.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(stay.description),
          ],
          if (stay.amenities.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Amenities', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final amenity in stay.amenities)
                  Chip(label: Text(amenity)),
              ],
            ),
          ],
          if (stay.houseRules.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('House rules', style: theme.textTheme.titleLarge),
            for (final rule in stay.houseRules) Text('• $rule'),
          ],
          const SizedBox(height: 20),
          Text('Rooms', style: theme.textTheme.titleLarge),
          if (stay.rooms.isEmpty) const Text('No room types are available.'),
          for (final room in stay.rooms)
            Card(
              child: ListTile(
                title: Text(room.name),
                subtitle: Text(
                  '${room.capacityInfo} · ${rupees(room.pricePerNight)} / night',
                ),
                trailing: allowReservation
                    ? const Icon(Icons.chevron_right)
                    : null,
                onTap: allowReservation
                    ? () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              BookingConfirmScreen(stay: stay, room: room),
                        ),
                      )
                    : null,
              ),
            ),
          const SizedBox(height: 12),
          Text(stay.cancellationPolicy),
          const SizedBox(height: 20),
          Text('Guest reviews', style: theme.textTheme.titleLarge),
          if (stay.reviews.isEmpty) const Text('No guest reviews yet.'),
          for (final review in stay.reviews)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                '${review.userName} · ★ ${review.rating.toStringAsFixed(0)}',
              ),
              subtitle: Text(review.comment),
            ),
        ],
      ),
    );
  }
}
