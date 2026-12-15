import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../models/stay_model.dart';
import '../stay_details/stay_detail_screen.dart';

class CompareStaysScreen extends StatelessWidget {
  final StayModel stay1;
  final StayModel stay2;

  const CompareStaysScreen({
    super.key,
    required this.stay1,
    required this.stay2,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: const Text('Compare Stays')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Top Cards Side by Side
            Row(
              children: [
                Expanded(child: _buildStayHeaderCard(context, stay1)),
                const SizedBox(width: 12),
                Expanded(child: _buildStayHeaderCard(context, stay2)),
              ],
            ),
            const SizedBox(height: 20),

            // Feature Comparison Table
            _buildComparisonRow(
              title: 'Starting Price / Night',
              value1: 'PKR ${stay1.startingPricePerNight.toInt()}',
              value2: 'PKR ${stay2.startingPricePerNight.toInt()}',
              highlight1:
                  stay1.startingPricePerNight < stay2.startingPricePerNight,
            ),
            _buildComparisonRow(
              title: 'Safety Score (0-100)',
              value1: '${stay1.safetyScore} / 100',
              value2: '${stay2.safetyScore} / 100',
              highlight1: stay1.safetyScore > stay2.safetyScore,
            ),
            _buildComparisonRow(
              title: 'Food Rating',
              value1: '⭐ ${stay1.foodRating}',
              value2: '⭐ ${stay2.foodRating}',
              highlight1: stay1.foodRating > stay2.foodRating,
            ),
            _buildComparisonRow(
              title: 'Rating & Reviews',
              value1: '⭐ ${stay1.rating} (${stay1.reviewCount})',
              value2: '⭐ ${stay2.rating} (${stay2.reviewCount})',
              highlight1: stay1.rating > stay2.rating,
            ),
            _buildComparisonRow(
              title: 'Nearest Campus',
              value1: stay1.nearbyCampuses.isNotEmpty
                  ? '${stay1.nearbyCampuses.first.campusName} (${stay1.nearbyCampuses.first.distanceKm})'
                  : 'N/A',
              value2: stay2.nearbyCampuses.isNotEmpty
                  ? '${stay2.nearbyCampuses.first.campusName} (${stay2.nearbyCampuses.first.distanceKm})'
                  : 'N/A',
            ),
            _buildComparisonRow(
              title: 'Cancellation Policy',
              value1: stay1.cancellationPolicy.split('—').first,
              value2: stay2.cancellationPolicy.split('—').first,
            ),

            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.primaryLight,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppTheme.primary.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.stars_rounded,
                    color: AppTheme.primary,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Best Value Verdict: ${stay1.startingPricePerNight < stay2.startingPricePerNight ? stay1.name : stay2.name} offers better student pricing!',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryDark,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStayHeaderCard(BuildContext context, StayModel stay) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Image.network(
            stay.photos.first,
            height: 110,
            width: double.infinity,
            fit: BoxFit.cover,
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stay.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${stay.area}, ${stay.city}',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => StayDetailScreen(stay: stay),
                        ),
                      );
                    },
                    child: const Text('View', style: TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComparisonRow({
    required String title,
    required String value1,
    required String value2,
    bool highlight1 = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  value1,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: highlight1 ? AppTheme.primary : AppTheme.textPrimary,
                  ),
                ),
              ),
              const ContainerHand(),
              Expanded(
                child: Text(
                  value2,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: (!highlight1 && value1 != value2)
                        ? AppTheme.primary
                        : AppTheme.textPrimary,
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

class ContainerHand extends StatelessWidget {
  const ContainerHand({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 20, color: AppTheme.border);
  }
}
