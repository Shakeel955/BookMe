import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/stay_model.dart';
import '../../services/database_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_button.dart';
import '../../widgets/data_panel.dart';
import '../../widgets/price_tag.dart';
import '../../widgets/rating_badge.dart';
import '../../widgets/section_header.dart';
import '../../widgets/stay_card.dart';
import '../booking/booking_confirm_screen.dart';
import 'gallery_screen.dart';

IconData amenityIcon(String amenity) {
  final name = amenity.toLowerCase();
  const icons = {
    'wifi': Icons.wifi,
    'wi-fi': Icons.wifi,
    'internet': Icons.wifi,
    'parking': Icons.local_parking,
    'kitchen': Icons.kitchen_outlined,
    'meal': Icons.restaurant_outlined,
    'breakfast': Icons.free_breakfast_outlined,
    'food': Icons.restaurant_outlined,
    'laundry': Icons.local_laundry_service_outlined,
    'air': Icons.ac_unit,
    'heater': Icons.thermostat,
    'heating': Icons.thermostat,
    'tv': Icons.tv,
    'security': Icons.security,
    'cctv': Icons.videocam_outlined,
    'generator': Icons.bolt,
    'power': Icons.bolt,
    'backup': Icons.bolt,
    'hot water': Icons.hot_tub_outlined,
    'bath': Icons.bathtub_outlined,
    'study': Icons.menu_book_outlined,
    'gym': Icons.fitness_center,
    'pool': Icons.pool,
    'elevator': Icons.elevator_outlined,
    'lift': Icons.elevator_outlined,
    'locker': Icons.lock_outline,
    'reception': Icons.support_agent,
    'common': Icons.weekend_outlined,
  };
  for (final entry in icons.entries) {
    if (name.contains(entry.key)) return entry.value;
  }
  return Icons.check_circle_outline;
}

class StayDetailScreen extends StatefulWidget {
  final StayModel stay;
  final bool allowReservation;
  const StayDetailScreen({
    super.key,
    required this.stay,
    this.allowReservation = true,
  });

  @override
  State<StayDetailScreen> createState() => _StayDetailScreenState();
}

class _StayDetailScreenState extends State<StayDetailScreen> {
  int _photo = 0;
  int _room = 0;
  bool _allReviews = false;

  StayModel get stay => widget.stay;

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

  void _openGallery() => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => GalleryScreen(photos: stay.photos, stayName: stay.name),
    ),
  );

  void _reserve() => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => BookingConfirmScreen(stay: stay, room: stay.rooms[_room]),
    ),
  );

  Widget _header(BuildContext context) {
    if (stay.photos.isEmpty) {
      return const StayPhoto(url: null);
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          itemCount: stay.photos.length,
          onPageChanged: (index) => setState(() => _photo = index),
          itemBuilder: (context, index) {
            final photo = StayPhoto(url: stay.photos[index]);
            return GestureDetector(
              onTap: _openGallery,
              child: index == 0
                  ? Hero(tag: 'stay-photo-${stay.id}', child: photo)
                  : photo,
            );
          },
        ),
        if (stay.photos.length > 1)
          Positioned(
            bottom: AppSpacing.lg,
            left: 0,
            right: 0,
            child: Semantics(
              label: 'Photo ${_photo + 1} of ${stay.photos.length}',
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < stay.photos.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == _photo ? 18 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        borderRadius: AppRadius.full,
                        color: i == _photo ? Colors.white : Colors.white54,
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visibleReviews = stay.reviews
        .where((review) => !review.hidden)
        .toList();
    final shownReviews = _allReviews
        ? visibleReviews
        : visibleReviews.take(3).toList();
    final canReserve = widget.allowReservation && stay.rooms.isNotEmpty;
    final room = stay.rooms.isEmpty ? null : stay.rooms[_room];

    return Scaffold(
      bottomNavigationBar: canReserve && room != null
          ? SafeArea(
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  border: Border(
                    top: BorderSide(color: context.palette.border),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PriceTag(amount: room.pricePerNight, large: true),
                          Text(
                            room.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    AppButton(label: 'Reserve', onPressed: _reserve),
                  ],
                ),
              ),
            )
          : null,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 300,
            backgroundColor: theme.colorScheme.surface,
            foregroundColor: theme.colorScheme.onSurface,
            title: Text(stay.name),
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.parallax,
              background: _header(context),
            ),
            actions: [
              if (stay.photos.length > 1)
                IconButton(
                  tooltip: 'View all ${stay.photos.length} photos',
                  icon: const Icon(Icons.photo_library_outlined),
                  onPressed: _openGallery,
                ),
            ],
          ),
          SliverPadding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            sliver: SliverList.list(
              children: [
                Text(stay.name, style: theme.textTheme.headlineMedium),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '${stay.type} · ${stay.area}, ${stay.city}',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    RatingBadge(rating: stay.rating, count: stay.reviewCount),
                  ],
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
                  const SizedBox(height: AppSpacing.md),
                  Text(stay.description, style: theme.textTheme.bodyLarge),
                ],
                if (stay.amenities.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.lg),
                  const SectionHeader(title: 'Amenities'),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final amenity in stay.amenities)
                        Container(
                          width: 104,
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: context.palette.surfaceAlt,
                            borderRadius: AppRadius.medium,
                          ),
                          child: Column(
                            children: [
                              Icon(
                                amenityIcon(amenity),
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                amenity,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
                if (stay.houseRules.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.lg),
                  const SectionHeader(title: 'House rules'),
                  for (final rule in stay.houseRules)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: Text('• $rule'),
                    ),
                ],
                const SizedBox(height: AppSpacing.lg),
                const SectionHeader(title: 'Rooms'),
                if (stay.rooms.isEmpty)
                  const Text('No room types are available.'),
                for (final (index, option) in stay.rooms.indexed)
                  _RoomCard(
                    room: option,
                    selected: canReserve && index == _room,
                    selectable: canReserve,
                    onTap: () => setState(() => _room = index),
                  ),
                const SizedBox(height: AppSpacing.sm),
                Text(stay.cancellationPolicy, style: theme.textTheme.bodySmall),
                const SizedBox(height: AppSpacing.lg),
                SectionHeader(
                  title: visibleReviews.isEmpty
                      ? 'Guest reviews'
                      : 'Guest reviews (${visibleReviews.length})',
                ),
                if (visibleReviews.isEmpty) const Text('No guest reviews yet.'),
                for (final review in shownReviews)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${review.userName} · ★ ${review.rating.toStringAsFixed(0)}',
                    ),
                    subtitle: Text(review.comment),
                  ),
                if (visibleReviews.length > 3 && !_allReviews)
                  TextButton(
                    onPressed: () => setState(() => _allReviews = true),
                    child: Text('Show all ${visibleReviews.length} reviews'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoomCard extends StatelessWidget {
  final RoomOption room;
  final bool selected;
  final bool selectable;
  final VoidCallback onTap;
  const _RoomCard({
    required this.room,
    required this.selected,
    required this.selectable,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Semantics(
        selected: selected,
        button: selectable,
        child: Card(
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.large,
            side: BorderSide(
              color: selected
                  ? theme.colorScheme.primary
                  : context.palette.border,
              width: selected ? 2 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: AppRadius.large,
            onTap: selectable ? onTap : null,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(room.name, style: theme.textTheme.titleMedium),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          room.capacityInfo,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        PriceTag(amount: room.pricePerNight),
                      ],
                    ),
                  ),
                  if (selectable)
                    Icon(
                      selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: selected
                          ? theme.colorScheme.primary
                          : context.palette.muted,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
