import 'package:flutter/material.dart';

import '../../models/stay_model.dart';
import '../../utils/booking_dates.dart';
import '../../widgets/stay_card.dart';
import '../stay_details/stay_detail_screen.dart';

class CompareStaysScreen extends StatelessWidget {
  final List<StayModel> stays;
  const CompareStaysScreen({super.key, required this.stays});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Compare stays')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final stay in stays)
                Expanded(
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        StayPhoto(url: stay.photos.firstOrNull, height: 105),
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                stay.name,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 8),
                              Text('${stay.area}, ${stay.city}'),
                              Text(
                                'From ${rupees(stay.startingPricePerNight)} / night',
                              ),
                              const SizedBox(height: 8),
                              Text(
                                stay.reviewCount == 0
                                    ? 'No reviews yet'
                                    : '★ ${stay.rating.toStringAsFixed(1)} · ${stay.reviewCount} reviews',
                              ),
                              const SizedBox(height: 8),
                              Text('Room types: ${stay.rooms.length}'),
                              if (stay.amenities.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(stay.amenities.join(', ')),
                              ],
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        StayDetailScreen(stay: stay),
                                  ),
                                ),
                                child: const Text('View stay'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
