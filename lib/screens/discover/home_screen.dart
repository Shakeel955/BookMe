import 'package:flutter/material.dart';

import '../../models/stay_model.dart';
import '../../services/auth_service.dart';
import '../../services/database_service.dart';
import '../../widgets/data_panel.dart';
import '../../widgets/stay_card.dart';
import '../../widgets/bookme_logo.dart';
import 'compare_stays_screen.dart';
import 'notifications_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _db = DatabaseService();
  late final _stays = _db.watchStays();
  late final _savedIds = _db.watchSavedIds();
  String _search = '';
  String? _type;
  double _maximumPrice = 0;
  bool _sortByPrice = false;
  final Set<String> _comparison = {};

  Future<void> _save(StayModel stay, bool saved) async {
    try {
      await _db.setSaved(stay.id, saved);
    } catch (error) {
      if (mounted) showOperationError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService().currentUser;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const BookMeLogo(size: 32),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                user == null ? 'Book me' : 'Hi, ${user.name.split(' ').first}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            ),
          ),
        ],
      ),
      body: DataPanel(
        stream: _stays,
        content: (context, catalog) => DataPanel(
          stream: _savedIds,
          content: (context, saved) {
            final query = _search.trim().toLowerCase();
            final visible = catalog.where((stay) {
              return (_type == null || stay.type == _type) &&
                  (_maximumPrice == 0 ||
                      stay.startingPricePerNight <= _maximumPrice) &&
                  '${stay.name} ${stay.city} ${stay.area}'
                      .toLowerCase()
                      .contains(query);
            }).toList();
            if (_sortByPrice) {
              visible.sort(
                (a, b) =>
                    a.startingPricePerNight.compareTo(b.startingPricePerNight),
              );
            }
            final selected = catalog
                .where((stay) => _comparison.contains(stay.id))
                .toList();

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
              children: [
                Text(
                  'Find your stay',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (value) => setState(() => _search = value),
                  decoration: const InputDecoration(
                    labelText: 'Search by city, area or stay name',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final type in [
                      'All',
                      'Hostel',
                      'Hotel',
                      'Guest House',
                    ])
                      ChoiceChip(
                        label: Text(type),
                        selected: (_type ?? 'All') == type,
                        onSelected: (_) =>
                            setState(() => _type = type == 'All' ? null : type),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  children: [
                    DropdownButton<double>(
                      value: _maximumPrice,
                      items: const [
                        DropdownMenuItem(
                          value: 0,
                          child: Text('Any nightly price'),
                        ),
                        DropdownMenuItem(
                          value: 3000,
                          child: Text('Up to PKR 3,000'),
                        ),
                        DropdownMenuItem(
                          value: 6000,
                          child: Text('Up to PKR 6,000'),
                        ),
                        DropdownMenuItem(
                          value: 10000,
                          child: Text('Up to PKR 10,000'),
                        ),
                      ],
                      onChanged: (value) =>
                          setState(() => _maximumPrice = value ?? 0),
                    ),
                    FilterChip(
                      label: const Text('Lowest price first'),
                      selected: _sortByPrice,
                      onSelected: (value) =>
                          setState(() => _sortByPrice = value),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (selected.length == 2)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.compare_arrows),
                    label: const Text('Compare selected stays'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CompareStaysScreen(stays: selected),
                      ),
                    ),
                  ),
                if (visible.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 36),
                    child: Text(
                      catalog.isEmpty
                          ? 'No stays have been published yet.'
                          : 'No stays match your search.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                for (final stay in visible)
                  StayCard(
                    key: ValueKey(stay.id),
                    stay: stay,
                    saved: saved.contains(stay.id),
                    onSave: () => _save(stay, !saved.contains(stay.id)),
                    compared: _comparison.contains(stay.id),
                    onCompare:
                        selected.length < 2 || _comparison.contains(stay.id)
                        ? () => setState(() {
                            _comparison.retainAll(
                              catalog.map((item) => item.id),
                            );
                            if (!_comparison.remove(stay.id)) {
                              _comparison.add(stay.id);
                            }
                          })
                        : null,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
