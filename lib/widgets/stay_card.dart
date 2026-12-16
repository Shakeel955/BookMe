import 'package:flutter/material.dart';

import 'photo_image.dart';

import '../models/stay_model.dart';
import '../screens/stay_details/stay_detail_screen.dart';
import '../theme/app_theme.dart';
import 'price_tag.dart';
import 'save_heart.dart';
import 'rating_badge.dart';

class StayPhoto extends StatelessWidget {
  final String? url;
  final double? height;
  const StayPhoto({super.key, required this.url, this.height});

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.apartment_rounded, size: 40)),
    );
    return SizedBox(
      height: height,
      width: double.infinity,
      child: (url ?? '').isEmpty
          ? fallback
          : PhotoImage(url: url!, fallback: (_) => fallback),
    );
  }
}

class StayCard extends StatelessWidget {
  final StayModel stay;
  final bool saved;
  final VoidCallback onSave;
  final bool compared;
  final VoidCallback? onCompare;
  const StayCard({
    super.key,
    required this.stay,
    required this.saved,
    required this.onSave,
    this.compared = false,
    this.onCompare,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => StayDetailScreen(stay: stay))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                Hero(
                  tag: 'stay-photo-${stay.id}',
                  child: StayPhoto(url: stay.photos.firstOrNull, height: 180),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: SaveHeart(saved: saved, onPressed: onSave),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    stay.name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      stay.type,
                      stay.area,
                      stay.city,
                    ].where((part) => part.isNotEmpty).join(' · '),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: PriceTag(amount: stay.startingPricePerNight),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      RatingBadge(rating: stay.rating, count: stay.reviewCount),
                    ],
                  ),
                  if (onCompare != null)
                    FilterChip(
                      label: const Text('Compare'),
                      selected: compared,
                      onSelected: (_) => onCompare!(),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact stay card for horizontal carousels.
class StayTile extends StatelessWidget {
  final StayModel stay;
  final bool saved;
  final VoidCallback onSave;
  const StayTile({
    super.key,
    required this.stay,
    required this.saved,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 260,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => StayDetailScreen(stay: stay)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  StayPhoto(url: stay.photos.firstOrNull, height: 140),
                  Positioned(
                    top: AppSpacing.xs,
                    right: AppSpacing.xs,
                    child: SaveHeart(saved: saved, onPressed: onSave),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      stay.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      [
                        stay.area,
                        stay.city,
                      ].where((part) => part.isNotEmpty).join(', '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: PriceTag(
                            amount: stay.startingPricePerNight,
                            suffix: '',
                          ),
                        ),
                        RatingBadge(
                          rating: stay.rating,
                          count: stay.reviewCount,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
