import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../models/stay_model.dart';
import '../../services/database_service.dart';

class AddListingWizardScreen extends StatefulWidget {
  const AddListingWizardScreen({super.key});

  @override
  State<AddListingWizardScreen> createState() => _AddListingWizardScreenState();
}

class _AddListingWizardScreenState extends State<AddListingWizardScreen> {
  int _currentStep = 0;
  String _propertyType = 'Hostel';

  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _priceController = TextEditingController(text: '3000');
  bool _isSubmitting = false;

  void _nextStep() async {
    if (_currentStep < 3) {
      setState(() => _currentStep++);
    } else {
      setState(() => _isSubmitting = true);

      final newStay = StayModel(
        id: 's_${DateTime.now().millisecondsSinceEpoch}',
        name: _nameController.text.trim().isEmpty
            ? 'Al-Madina Student Hostel'
            : _nameController.text.trim(),
        type: _propertyType,
        area: 'G-11',
        city: 'Islamabad',
        address: _addressController.text.trim().isEmpty
            ? 'Street 5, Sector G-11/2, Islamabad'
            : _addressController.text.trim(),
        rating: 5.0,
        reviewCount: 1,
        safetyScore: 98,
        foodRating: 4.8,
        startingPricePerNight: double.tryParse(_priceController.text) ?? 3000,
        photos: [
          'https://images.unsplash.com/photo-1555854877-bab0e564b8d5?w=800',
        ],
        description: 'Newly listed student hostel in Islamabad.',
        nearbyCampuses: [
          CampusDistance(
            campusName: 'NUST / FAST',
            distanceKm: '2.0 km',
            travelTimeMins: 6,
          ),
        ],
        amenities: [
          'Wi-Fi',
          '3 Daily Meals',
          'Security Guard',
          'Generator Backup',
        ],
        houseRules: ['Quiet hours after 10 PM', 'CNIC required'],
        cancellationPolicy:
            'Flexible — Free cancellation up to 48h before check-in',
        rooms: [
          RoomOption(
            id: 'r_new',
            name: 'Standard Dorm Bed',
            pricePerNight: double.tryParse(_priceController.text) ?? 3000,
            bedsAvailable: 4,
            capacityInfo: 'Single bed in Shared Room',
            features: ['Attached Bath', 'Study Desk', 'Locker'],
          ),
        ],
        reviews: [],
        isStudentPick: true,
      );

      await DatabaseService().addListing(newStay);

      if (!mounted) return;
      setState(() => _isSubmitting = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Listing submitted & active! BookMe team will review within 24 hours.',
          ),
          backgroundColor: AppTheme.success,
        ),
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: const Text('List Your Place')),
      body: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(
              value: (_currentStep + 1) / 4,
              backgroundColor: AppTheme.border,
              color: AppTheme.primary,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Step ${_currentStep + 1} of 4',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
                  Text(
                    _currentStep == 0
                        ? 'Property Type'
                        : (_currentStep == 1
                              ? 'Name & Address'
                              : (_currentStep == 2
                                    ? 'Rooms & Price'
                                    : 'Review & Submit')),
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_currentStep == 0) ...[
                      const Text(
                        'What type of place are you listing?',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildTypeCard(
                        'Hostel',
                        'Ideal for student dorms & shared rooms',
                        Icons.bed_rounded,
                      ),
                      _buildTypeCard(
                        'Guest House',
                        'Private rooms & executive family suites',
                        Icons.house_rounded,
                      ),
                      _buildTypeCard(
                        'Hotel',
                        'Commercial hotel rooms & services',
                        Icons.hotel_rounded,
                      ),
                    ] else if (_currentStep == 1) ...[
                      const Text(
                        'Property Details',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Property Name',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          hintText: 'e.g. Al-Madina Student Hostel',
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Full Address (Islamabad / Rawalpindi)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _addressController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          hintText: 'Street 5, Sector G-11/2, Islamabad',
                        ),
                      ),
                    ] else if (_currentStep == 2) ...[
                      const Text(
                        'Rooms & Nightly Pricing',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Starting Price per Bed / Night (PKR)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _priceController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          hintText: '3000',
                          prefixIcon: Icon(Icons.money_rounded),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Select Included Amenities',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children:
                            [
                              'Wi-Fi',
                              '3 Daily Meals',
                              'Study Desk',
                              'AC',
                              'Security Guard',
                              'Generator Backup',
                            ].map((item) {
                              return FilterChip(
                                label: Text(item),
                                selected: true,
                                onSelected: (_) {},
                              );
                            }).toList(),
                      ),
                    ] else if (_currentStep == 3) ...[
                      const Text(
                        'Review Your Listing',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _nameController.text.isEmpty
                                    ? 'Al-Madina Student Hostel'
                                    : _nameController.text,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _addressController.text.isEmpty
                                    ? 'Sector G-11/2, Islamabad'
                                    : _addressController.text,
                                style: const TextStyle(
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                              const Divider(height: 20),
                              Text(
                                'Property Type: $_propertyType',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'Starting Rate: PKR ${_priceController.text} / night',
                                style: const TextStyle(
                                  color: AppTheme.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Note: New listings undergo a short admin verification check before going live to ensure guest safety.',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            Container(
              padding: const EdgeInsets.all(20),
              color: Colors.white,
              child: Row(
                children: [
                  if (_currentStep > 0) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => setState(() => _currentStep--),
                        child: const Text('Back'),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _nextStep,
                      child: _isSubmitting
                          ? const CircularProgressIndicator(color: Colors.white)
                          : Text(
                              _currentStep == 3 ? 'Submit Listing' : 'Continue',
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

  Widget _buildTypeCard(String title, String subtitle, IconData icon) {
    final isSelected = _propertyType == title;
    return RadioGroup<String>(
      groupValue: _propertyType,
      onChanged: (value) {
        if (value != null) setState(() => _propertyType = value);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        child: Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: isSelected ? AppTheme.primary : AppTheme.border,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: ListTile(
            onTap: () => setState(() => _propertyType = title),
            leading: Icon(
              icon,
              color: isSelected ? AppTheme.primary : AppTheme.textSecondary,
              size: 28,
            ),
            title: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              subtitle,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
              ),
            ),
            trailing: Radio<String>(
              value: title,
              fillColor: WidgetStatePropertyAll(AppTheme.primary),
            ),
          ),
        ),
      ),
    );
  }
}
