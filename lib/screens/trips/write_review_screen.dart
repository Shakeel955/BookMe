import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../models/booking_model.dart';

class WriteReviewScreen extends StatefulWidget {
  final BookingModel booking;

  const WriteReviewScreen({super.key, required this.booking});

  @override
  State<WriteReviewScreen> createState() => _WriteReviewScreenState();
}

class _WriteReviewScreenState extends State<WriteReviewScreen> {
  double _overallRating = 5.0;
  double _cleanlinessRating = 5.0;
  double _foodRating = 4.5;
  double _staffRating = 5.0;

  final _commentController = TextEditingController();

  void _submitReview() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Review submitted! Thank you for helping fellow students.',
        ),
        backgroundColor: AppTheme.success,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: const Text('Write a Review')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.booking.stay.name,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.booking.room.name,
                style: const TextStyle(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 24),

              // Overall Star Rating Slider
              const Text(
                'Overall Rating',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  5,
                  (index) => IconButton(
                    iconSize: 36,
                    icon: Icon(
                      index < _overallRating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: AppTheme.accent,
                    ),
                    onPressed: () =>
                        setState(() => _overallRating = (index + 1).toDouble()),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Detailed category ratings
              _buildCategoryRatingSlider(
                'Cleanliness',
                _cleanlinessRating,
                (val) => setState(() => _cleanlinessRating = val),
              ),
              _buildCategoryRatingSlider(
                'Mess & Food Quality',
                _foodRating,
                (val) => setState(() => _foodRating = val),
              ),
              _buildCategoryRatingSlider(
                'Staff & Warden Behaviour',
                _staffRating,
                (val) => setState(() => _staffRating = val),
              ),

              const SizedBox(height: 24),

              const Text(
                'Share your Experience',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _commentController,
                maxLines: 4,
                decoration: const InputDecoration(
                  hintText: 'Tell students about Wi-Fi speed, food quality, quiet hours, and safety...',
                ),
              ),

              const SizedBox(height: 32),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _submitReview,
                  child: const Text('Submit Review'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryRatingSlider(
    String title,
    double value,
    ValueChanged<double> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              Text(
                '⭐ ${value.toStringAsFixed(1)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppTheme.accent,
                ),
              ),
            ],
          ),
          Slider(
            value: value,
            min: 1.0,
            max: 5.0,
            divisions: 8,
            activeColor: AppTheme.primary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
