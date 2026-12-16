import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../models/stay_model.dart';
import '../../services/listing_repository.dart';
import '../../widgets/data_panel.dart';
import '../../widgets/email_verification_banner.dart';
import '../../widgets/photo_grid_editor.dart';

/// Submits a new property, or edits one of the host's own ([editing]).
class AddListingWizardScreen extends StatefulWidget {
  final StayModel? editing;
  const AddListingWizardScreen({super.key, this.editing});

  @override
  State<AddListingWizardScreen> createState() => _AddListingWizardScreenState();
}

class _RoomFields {
  final name = TextEditingController();
  final price = TextEditingController();
  final units = TextEditingController(text: '1');
  final capacity = TextEditingController(text: '1');

  /// Set for a room that is already saved: it cannot be removed and its units
  /// cannot go below what is saved (bookings depend on them).
  final RoomOption? saved;

  _RoomFields([this.saved]) {
    final room = saved;
    if (room != null) {
      name.text = room.name;
      price.text = room.pricePerNight.round().toString();
      units.text = room.bedsAvailable.toString();
      capacity.text = room.guestCapacity.toString();
    }
  }

  void dispose() {
    name.dispose();
    price.dispose();
    units.dispose();
    capacity.dispose();
  }

  ListingRoomInput toInput() => ListingRoomInput(
    name: name.text,
    pricePerNight: int.parse(price.text.trim()),
    bedsAvailable: int.parse(units.text.trim()),
    guestCapacity: int.parse(capacity.text.trim()),
  );
}

class _AddListingWizardScreenState extends State<AddListingWizardScreen> {
  final _repository = ListingRepository();
  final _form = GlobalKey<FormState>();
  late final _listingId = widget.editing?.id ?? _repository.newListingId();
  late final _name = TextEditingController(text: widget.editing?.name);
  late final _city = TextEditingController(text: widget.editing?.city);
  late final _area = TextEditingController(text: widget.editing?.area);
  late final _address = TextEditingController(text: widget.editing?.address);
  late final _description = TextEditingController(
    text: widget.editing?.description,
  );
  late final _amenities = TextEditingController(
    text: widget.editing?.amenities.join(', '),
  );
  late final _rules = TextEditingController(
    text: widget.editing?.houseRules.join('\n'),
  );
  late final List<_RoomFields> _rooms = [
    for (final room in widget.editing?.rooms ?? const <RoomOption>[])
      _RoomFields(room),
    if (widget.editing == null) _RoomFields(),
  ];
  late List<ListingPhoto> _photos = [
    for (final photo in widget.editing?.photos ?? const <String>[])
      ListingPhoto.saved(photo),
  ];
  late String _type = widget.editing?.type ?? 'Hostel';
  bool _busy = false;
  String? _photoError;

  bool get _isEditing => widget.editing != null;

  @override
  void dispose() {
    for (final controller in [
      _name,
      _city,
      _area,
      _address,
      _description,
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

  bool get _needsReview {
    final stay = widget.editing;
    if (stay == null || stay.approval != 'published') return false;
    return _name.text.trim() != stay.name ||
        _type != stay.type ||
        _address.text.trim() != stay.address ||
        _rooms.length > stay.rooms.length;
  }

  Future<void> _submit() async {
    if (_busy) return;
    final valid = _form.currentState!.validate();
    setState(
      () => _photoError = _photos.isEmpty ? 'Add at least one photo.' : null,
    );
    if (!valid || _photos.isEmpty) return;
    if (_needsReview) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Send for review?'),
          content: const Text(
            'Changing the name, type or address, or adding a room type, takes '
            'the listing off search until BookMe approves it again. Existing '
            'reservations are not affected.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Back'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Save changes'),
            ),
          ],
        ),
      );
      if (proceed != true || !mounted) return;
    }
    setState(() => _busy = true);
    try {
      final rooms = _rooms.map((room) => room.toInput()).toList();
      if (_isEditing) {
        await _repository.updateListing(
          listingId: _listingId,
          name: _name.text,
          type: _type,
          city: _city.text,
          area: _area.text,
          address: _address.text,
          description: _description.text,
          photos: _photos,
          amenities: _amenities.text,
          houseRules: _rules.text,
          rooms: rooms,
        );
      } else {
        await _repository.submitListing(
          listingId: _listingId,
          name: _name.text,
          type: _type,
          city: _city.text,
          area: _area.text,
          address: _address.text,
          description: _description.text,
          photos: _photos,
          amenities: _amenities.text,
          houseRules: _rules.text,
          rooms: rooms,
        );
      }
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

  Widget _number(
    TextEditingController controller,
    String label,
    int max, {
    int min = 1,
    String? helper,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextFormField(
      controller: controller,
      enabled: !_busy,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label, helperText: helper),
      validator: (value) {
        final number = int.tryParse(value!.trim());
        return number == null || number < min || number > max
            ? 'Enter a whole number from $min to $max.'
            : null;
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit property' : 'Submit a property'),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const EmailVerificationBanner(),
            ListenableBuilder(
              listenable: Listenable.merge([
                _name,
                _city,
                _area,
                _address,
                _description,
              ]),
              builder: (context, _) => _StepIndicator(
                steps: [
                  (
                    'Details',
                    [
                      _name,
                      _city,
                      _area,
                      _address,
                      _description,
                    ].every((field) => field.text.trim().isNotEmpty),
                  ),
                  ('Photos', _photos.isNotEmpty),
                  ('Rooms', _rooms.isNotEmpty),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (_isEditing)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'Changing the name, type or address, or adding a room type, '
                  'sends the listing back to BookMe for review.',
                ),
              ),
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
            PhotoGridEditor(
              photos: _photos,
              enabled: !_busy,
              onChanged: (photos) => setState(() {
                _photos = photos;
                _photoError = null;
              }),
            ),
            if (_photoError != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _photoError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 16),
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
                          if (_rooms.length > 1 && room.saved == null)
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
                      _number(
                        room.price,
                        'Nightly price in PKR',
                        1000000,
                        helper: _isEditing && index == 0
                            ? 'The first room type must be the cheapest.'
                            : null,
                      ),
                      _number(
                        room.units,
                        'Number of bookable units',
                        500,
                        min: room.saved?.bedsAvailable ?? 1,
                        helper: room.saved == null
                            ? null
                            : 'Can be raised, not lowered. To take units out '
                                  'of sale, block their dates.',
                      ),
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
            if (_busy) const LinearProgressIndicator(),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(
                _busy
                    ? 'Saving and uploading photos…'
                    : _isEditing
                    ? 'Save changes'
                    : 'Submit for approval',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows which parts of the listing form are filled in.
class _StepIndicator extends StatelessWidget {
  final List<(String, bool)> steps;
  const _StepIndicator({required this.steps});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        for (final (index, step) in steps.indexed) ...[
          if (index > 0)
            Expanded(
              child: Divider(
                thickness: 2,
                color: steps[index - 1].$2
                    ? theme.colorScheme.primary
                    : context.palette.border,
              ),
            ),
          Semantics(
            label: '${step.$1}, ${step.$2 ? 'complete' : 'not complete'}',
            excludeSemantics: true,
            child: Column(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: step.$2
                      ? theme.colorScheme.primary
                      : context.palette.surfaceAlt,
                  foregroundColor: step.$2
                      ? theme.colorScheme.onPrimary
                      : context.palette.muted,
                  child: step.$2
                      ? const Icon(Icons.check, size: 16)
                      : Text('${index + 1}'),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(step.$1, style: theme.textTheme.labelSmall),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
