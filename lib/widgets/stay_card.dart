import 'package:flutter/material.dart';

import '../models/stay_model.dart';
import '../screens/stay_details/stay_detail_screen.dart';
import '../utils/booking_dates.dart';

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
          : Image.network(
              url!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
            ),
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
                StayPhoto(url: stay.photos.firstOrNull, height: 180),
                Positioned(
                  top: 8,
                  right: 8,
                  child: IconButton.filledTonal(
                    tooltip: saved ? 'Remove saved stay' : 'Save stay',
                    icon: Icon(saved ? Icons.favorite : Icons.favorite_border),
                    onPressed: onSave,
                  ),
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
                      Text('${rupees(stay.startingPricePerNight)} / night'),
                      if (stay.reviewCount > 0)
                        Text(
                          '★ ${stay.rating.toStringAsFixed(1)} (${stay.reviewCount})',
                        ),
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
