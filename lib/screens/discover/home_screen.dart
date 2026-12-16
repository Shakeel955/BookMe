import 'package:flutter/material.dart';

import '../../models/stay_model.dart';
import '../../services/auth_service.dart';
import '../../services/database_service.dart';
import '../../services/notification_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/booking_dates.dart';
import '../../widgets/data_panel.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/fade_in.dart';
import '../../widgets/section_header.dart';
import '../../widgets/stay_card.dart';
import 'compare_stays_screen.dart';
import 'notifications_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

/// Search filters chosen in the bottom sheet.
class _Filters {
  double maximumPrice;
  final Set<String> amenities;
  bool sortByPrice;
  _Filters({
    this.maximumPrice = 0,
    Set<String>? amenities,
    this.sortByPrice = false,
  }) : amenities = amenities ?? {};

  bool get active => maximumPrice > 0 || amenities.isNotEmpty || sortByPrice;
}

const _categories = [
  (label: 'All', type: null, icon: Icons.apps_rounded),
  (label: 'Hostel', type: 'Hostel', icon: Icons.bed_outlined),
  (label: 'Hotel', type: 'Hotel', icon: Icons.apartment_rounded),
  (label: 'Guest House', type: 'Guest House', icon: Icons.house_outlined),
];

class _HomeScreenState extends State<HomeScreen> {
  final _db = DatabaseService();
  int _stayLimit = DatabaseService.pageSize;
  late Stream<List<StayModel>> _stays = _db.watchStays(limit: _stayLimit);
  late final _savedIds = _db.watchSavedIds();
  String _search = '';
  String? _type;
  _Filters _filters = _Filters();
  final Set<String> _comparison = {};

  Future<void> _save(StayModel stay, bool saved) async {
    try {
      await _db.setSaved(stay.id, saved);
    } catch (error) {
      if (mounted) showOperationError(context, error);
    }
  }

  Future<void> _openFilters(List<StayModel> catalog) async {
    final top = catalog.fold<double>(
      0,
      (best, stay) =>
          stay.startingPricePerNight > best ? stay.startingPricePerNight : best,
    );
    final ceiling = ((top / 500).ceil() * 500).clamp(1000, 50000).toDouble();
    final choices = <String>{
      for (final stay in catalog) ...stay.amenities,
    }.toList()..sort();
    final next = await showModalBottomSheet<_Filters>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _FilterSheet(
        initial: _filters,
        ceiling: ceiling,
        amenityChoices: choices,
      ),
    );
    if (next != null) setState(() => _filters = next);
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService().currentUser;
    final theme = Theme.of(context);
    final first = user?.name.trim().split(RegExp(r'\s+')).first ?? '';
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        titleSpacing: AppSpacing.lg,
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: theme.colorScheme.primaryContainer,
              foregroundColor: theme.colorScheme.onPrimaryContainer,
              child: Text(
                first.isEmpty ? 'B' : first.characters.first.toUpperCase(),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Welcome', style: theme.textTheme.bodySmall),
                  Text(
                    first.isEmpty ? 'Book me' : first,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: ValueListenableBuilder<int>(
              valueListenable: NotificationService.instance.unread,
              builder: (context, unread, child) => Badge(
                isLabelVisible: unread > 0,
                label: Text(unread >= 50 ? '50+' : '$unread'),
                child: child,
              ),
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: DataPanel(
        photoSkeleton: true,
        stream: _stays,
        content: (context, catalog) => DataPanel(
          photoSkeleton: true,
          stream: _savedIds,
          content: (context, saved) {
            final query = _search.trim().toLowerCase();
            final searching =
                query.isNotEmpty || _type != null || _filters.active;
            final visible = catalog.where((stay) {
              return (_type == null || stay.type == _type) &&
                  (_filters.maximumPrice == 0 ||
                      stay.startingPricePerNight <= _filters.maximumPrice) &&
                  _filters.amenities.every(stay.amenities.contains) &&
                  '${stay.name} ${stay.city} ${stay.area}'
                      .toLowerCase()
                      .contains(query);
            }).toList();
            if (_filters.sortByPrice) {
              visible.sort(
                (a, b) =>
                    a.startingPricePerNight.compareTo(b.startingPricePerNight),
              );
            }
            final selected = catalog
                .where((stay) => _comparison.contains(stay.id))
                .toList();
            final cheapShared =
                catalog.where((stay) => stay.type != 'Hotel').toList()..sort(
                  (a, b) => a.startingPricePerNight.compareTo(
                    b.startingPricePerNight,
                  ),
                );
            final popular =
                catalog.where((stay) => stay.reviewCount > 0).toList()..sort(
                  (a, b) => b.reviewCount != a.reviewCount
                      ? b.reviewCount.compareTo(a.reviewCount)
                      : b.rating.compareTo(a.rating),
                );

            Widget carousel(String title, List<StayModel> stays) {
              if (stays.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeader(title: title),
                  SizedBox(
                    // Grows with the text size so large text never overflows.
                    height:
                        252 +
                        (MediaQuery.textScalerOf(context).scale(16) / 16 - 1)
                                .clamp(0.0, 1.0) *
                            230,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: stays.length > 8 ? 8 : stays.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(width: AppSpacing.md),
                      itemBuilder: (context, index) => StayTile(
                        key: ValueKey('$title-${stays[index].id}'),
                        stay: stays[index],
                        saved: saved.contains(stays[index].id),
                        onSave: () => _save(
                          stays[index],
                          !saved.contains(stays[index].id),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
              );
            }

            return ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.dockClearance,
              ),
              children: [
                Text('Find your stay', style: theme.textTheme.headlineMedium),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        onChanged: (value) => setState(() => _search = value),
                        textInputAction: TextInputAction.search,
                        decoration: const InputDecoration(
                          hintText: 'Search city, area or stay name',
                          prefixIcon: Icon(Icons.search),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    IconButton.filled(
                      tooltip: 'Filters',
                      onPressed: () => _openFilters(catalog),
                      icon: Badge(
                        isLabelVisible: _filters.active,
                        smallSize: 8,
                        child: const Icon(Icons.tune),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  height: 48,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _categories.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(width: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final category = _categories[index];
                      return ChoiceChip(
                        showCheckmark: false,
                        avatar: Icon(category.icon, size: 18),
                        label: Text(category.label),
                        selected: _type == category.type,
                        onSelected: (_) =>
                            setState(() => _type = category.type),
                      );
                    },
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (selected.length == 2)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.compare_arrows),
                      label: const Text('Compare selected stays'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => CompareStaysScreen(stays: selected),
                        ),
                      ),
                    ),
                  ),
                if (!searching) ...[
                  carousel('Student picks', cheapShared),
                  carousel('Popular', popular),
                  SectionHeader(title: 'All stays'),
                ] else
                  SectionHeader(
                    title:
                        '${visible.length} '
                        '${visible.length == 1 ? 'stay' : 'stays'} found',
                  ),
                if (visible.isEmpty)
                  EmptyState(
                    icon: Icons.search_off,
                    message: catalog.isEmpty
                        ? 'No stays have been published yet.'
                        : 'No stays match your search.',
                    actionLabel: searching ? 'Clear filters' : null,
                    onAction: searching
                        ? () => setState(() {
                            _search = '';
                            _type = null;
                            _filters = _Filters();
                          })
                        : null,
                  ),
                for (final (index, stay) in visible.indexed)
                  FadeIn(
                    key: ValueKey(stay.id),
                    index: index,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: StayCard(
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
                    ),
                  ),
                if (catalog.length >= _stayLimit)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: OutlinedButton(
                      onPressed: () => setState(() {
                        _stayLimit += DatabaseService.pageSize;
                        _stays = _db.watchStays(limit: _stayLimit);
                      }),
                      child: Text(
                        searching ? 'Search more stays' : 'Show more stays',
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  final _Filters initial;
  final double ceiling;
  final List<String> amenityChoices;
  const _FilterSheet({
    required this.initial,
    required this.ceiling,
    required this.amenityChoices,
  });

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late double _price = widget.initial.maximumPrice == 0
      ? widget.ceiling
      : widget.initial.maximumPrice.clamp(500, widget.ceiling);
  late final Set<String> _amenities = {...widget.initial.amenities};
  late bool _sort = widget.initial.sortByPrice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Filters', style: theme.textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.lg),
            Text(
              _price >= widget.ceiling
                  ? 'Any nightly price'
                  : 'Up to ${rupees(_price)} per night',
              style: theme.textTheme.titleMedium,
            ),
            Slider(
              value: _price,
              min: 500,
              max: widget.ceiling,
              divisions: ((widget.ceiling - 500) / 500).round(),
              label: rupees(_price),
              onChanged: (value) => setState(() => _price = value),
            ),
            if (widget.amenityChoices.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text('Amenities', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (final amenity in widget.amenityChoices)
                    FilterChip(
                      label: Text(amenity),
                      selected: _amenities.contains(amenity),
                      onSelected: (on) => setState(
                        () => on
                            ? _amenities.add(amenity)
                            : _amenities.remove(amenity),
                      ),
                    ),
                ],
              ),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Lowest price first'),
              value: _sort,
              onChanged: (value) => setState(() => _sort = value),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(_Filters()),
                    child: const Text('Reset'),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(
                      _Filters(
                        maximumPrice: _price >= widget.ceiling ? 0 : _price,
                        amenities: _amenities,
                        sortByPrice: _sort,
                      ),
                    ),
                    child: const Text('Show stays'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
