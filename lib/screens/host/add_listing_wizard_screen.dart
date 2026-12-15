import 'package:flutter/material.dart';

import '../../services/database_service.dart';
import '../../widgets/data_panel.dart';

class AddListingWizardScreen extends StatefulWidget {
  const AddListingWizardScreen({super.key});

  @override
  State<AddListingWizardScreen> createState() => _AddListingWizardScreenState();
}

class _RoomFields {
  final name = TextEditingController();
  final price = TextEditingController();
  final units = TextEditingController(text: '1');
  final capacity = TextEditingController(text: '1');

  void dispose() {
    name.dispose();
    price.dispose();
    units.dispose();
    capacity.dispose();
  }

  Map<String, Object?> toMap() => {
    'name': name.text.trim(),
    'pricePerNight': int.parse(price.text.trim()),
    'bedsAvailable': int.parse(units.text.trim()),
    'guestCapacity': int.parse(capacity.text.trim()),
  };
}

class _AddListingWizardScreenState extends State<AddListingWizardScreen> {
  final _db = DatabaseService();
  final _form = GlobalKey<FormState>();
  late final _listingId = _db.newListingId();
  final _name = TextEditingController();
  final _city = TextEditingController();
  final _area = TextEditingController();
  final _address = TextEditingController();
  final _description = TextEditingController();
  final _photos = TextEditingController();
  final _amenities = TextEditingController();
  final _rules = TextEditingController();
  final _rooms = [_RoomFields()];
  String _type = 'Hostel';
  bool _busy = false;

  @override
  void dispose() {
    for (final controller in [
      _name,
      _city,
      _area,
      _address,
      _description,
      _photos,
      _amenities,
      _rules,
    ]) {
      controller.dispose();
    }
    for (final room in _rooms) {
      room.dispose();
    }
    super.dispose();
  }

  List<String> get _photoLinks => _photos.text
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await _db.perform('submitListing', {
        'listingId': _listingId,
        'name': _name.text.trim(),
        'type': _type,
        'city': _city.text.trim(),
        'area': _area.text.trim(),
        'address': _address.text.trim(),
        'description': _description.text.trim(),
        'photos': _photoLinks,
        'amenities': _amenities.text.trim(),
        'houseRules': _rules.text.trim(),
        'rooms': _rooms.map((room) => room.toMap()).toList(),
      });
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) showOperationError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label,
    int max, {
    bool optional = false,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextFormField(
      controller: controller,
      enabled: !_busy,
      maxLength: max,
      maxLines: lines,
      decoration: InputDecoration(labelText: label),
      validator: (value) =>
          !optional && value!.trim().isEmpty ? 'Enter $label.' : null,
    ),
  );

  Widget _number(TextEditingController controller, String label, int max) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextFormField(
          controller: controller,
          enabled: !_busy,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: label),
          validator: (value) {
            final number = int.tryParse(value!.trim());
            return number == null || number < 1 || number > max
                ? 'Enter a whole number from 1 to $max.'
                : null;
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Submit a property')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _field(_name, 'Property name', 100),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Property type'),
              items: const [
                DropdownMenuItem(value: 'Hostel', child: Text('Hostel')),
                DropdownMenuItem(value: 'Hotel', child: Text('Hotel')),
                DropdownMenuItem(
                  value: 'Guest House',
                  child: Text('Guest House'),
                ),
              ],
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _type = value!),
            ),
            const SizedBox(height: 12),
            _field(_city, 'City', 100),
            _field(_area, 'Area', 100),
            _field(_address, 'Street address', 220),
            _field(_description, 'Description', 2000, lines: 4),
            TextFormField(
              controller: _photos,
              enabled: !_busy,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Public HTTPS photo links',
                helperText: 'Enter one link per line.',
              ),
              validator: (_) {
                if (_photoLinks.isEmpty || _photoLinks.length > 8) {
                  return 'Add between 1 and 8 photo links.';
                }
                for (final link in _photoLinks) {
                  final uri = Uri.tryParse(link);
                  if (link.length > 1000 ||
                      uri == null ||
                      uri.scheme != 'https' ||
                      uri.host.isEmpty ||
                      uri.userInfo.isNotEmpty) {
                    return 'Enter valid public HTTPS photo links.';
                  }
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            _field(
              _amenities,
              'Amenities (comma-separated)',
              500,
              optional: true,
            ),
            _field(
              _rules,
              'House rules (one per line)',
              500,
              optional: true,
              lines: 3,
            ),
            for (final (index, room) in _rooms.indexed)
              Card(
                key: ObjectKey(room),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Room type ${index + 1}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (_rooms.length > 1)
                            IconButton(
                              tooltip: 'Remove room type',
                              onPressed: _busy
                                  ? null
                                  : () {
                                      setState(() => _rooms.remove(room));
                                      WidgetsBinding.instance
                                          .addPostFrameCallback(
                                            (_) => room.dispose(),
                                          );
                                    },
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                        ],
                      ),
                      _field(room.name, 'Room type name', 100),
                      _number(room.price, 'Nightly price in PKR', 1000000),
                      _number(room.units, 'Number of bookable units', 500),
                      _number(room.capacity, 'Guests per unit', 20),
                    ],
                  ),
                ),
              ),
            if (_rooms.length < 10)
              TextButton.icon(
                onPressed: _busy
                    ? null
                    : () => setState(() => _rooms.add(_RoomFields())),
                label: const Text('Add another room type'),
                icon: const Icon(Icons.add),
              ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Guests pay at the property. BookMe reviews this listing before it appears in search.',
              ),
            ),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_busy ? 'Submitting…' : 'Submit for approval'),
            ),
          ],
        ),
      ),
    );
  }
}
