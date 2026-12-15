import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../models/stay_model.dart';
import '../booking/booking_confirm_screen.dart';

class ChooseRoomScreen extends StatefulWidget {
  final StayModel stay;

  const ChooseRoomScreen({super.key, required this.stay});

  @override
  State<ChooseRoomScreen> createState() => _ChooseRoomScreenState();
}

class _ChooseRoomScreenState extends State<ChooseRoomScreen> {
  RoomOption? _selectedRoom;

  @override
  void initState() {
    super.initState();
    if (widget.stay.rooms.isNotEmpty) {
      _selectedRoom = widget.stay.rooms.first;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: const Text('Choose a Room / Bed')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: RadioGroup<String>(
                groupValue: _selectedRoom?.id,
                onChanged: (value) {
                  if (value == null) return;
                  setState(
                    () => _selectedRoom = widget.stay.rooms.firstWhere(
                      (room) => room.id == value,
                    ),
                  );
                },
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: widget.stay.rooms.length,
                  itemBuilder: (context, index) {
                    final room = widget.stay.rooms[index];
                    final isSelected = _selectedRoom?.id == room.id;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      child: Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: isSelected
                                ? AppTheme.primary
                                : AppTheme.border,
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => setState(() => _selectedRoom = room),
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        room.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                    Radio<String>(
                                      value: room.id,
                                      fillColor: WidgetStatePropertyAll(
                                        AppTheme.primary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  room.capacityInfo,
                                  style: const TextStyle(
                                    color: AppTheme.textSecondary,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: room.features.map((feat) {
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.background,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: AppTheme.border,
                                        ),
                                      ),
                                      child: Text(
                                        '✓ $feat',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: room.bedsAvailable <= 2
                                            ? Colors.amber.shade100
                                            : AppTheme.primaryLight,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        room.bedsAvailable <= 2
                                            ? '⚡ Only ${room.bedsAvailable} left!'
                                            : '✓ ${room.bedsAvailable} available',
                                        style: TextStyle(
                                          color: room.bedsAvailable <= 2
                                              ? Colors.amber.shade900
                                              : AppTheme.primaryDark,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      'PKR ${room.pricePerNight.toInt()} / night',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: AppTheme.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(16),
              color: Colors.white,
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _selectedRoom == null
                      ? null
                      : () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => BookingConfirmScreen(
                                stay: widget.stay,
                                selectedRoom: _selectedRoom!,
                              ),
                            ),
                          );
                        },
                  child: const Text('Proceed to Confirm Booking'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
