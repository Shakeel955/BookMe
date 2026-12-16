import 'package:flutter/material.dart';

import '../../widgets/empty_state.dart';
import '../../services/database_service.dart';
import '../../widgets/data_panel.dart';
import '../../widgets/stay_card.dart';

class SavedStaysScreen extends StatefulWidget {
  const SavedStaysScreen({super.key});

  @override
  State<SavedStaysScreen> createState() => _SavedStaysScreenState();
}

class _SavedStaysScreenState extends State<SavedStaysScreen> {
  final _db = DatabaseService();
  late final _stays = _db.watchStays();
  late final _savedIds = _db.watchSavedIds();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Saved stays')),
      body: DataPanel(
        stream: _savedIds,
        content: (context, ids) => DataPanel(
          stream: _stays,
          content: (context, catalog) {
            final stays = catalog
                .where((stay) => ids.contains(stay.id))
                .toList();
            if (stays.isEmpty) {
              return const EmptyState(
                message: 'Save a stay from Home to find it here.',
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
              itemCount: stays.length,
              itemBuilder: (context, index) {
                final stay = stays[index];
                return StayCard(
                  stay: stay,
                  saved: true,
                  onSave: () async {
                    try {
                      await _db.setSaved(stay.id, false);
                    } catch (error) {
                      if (context.mounted) showOperationError(context, error);
                    }
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}
