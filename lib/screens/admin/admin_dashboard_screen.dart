import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../services/database_service.dart';
import '../../widgets/data_panel.dart';
import '../stay_details/stay_detail_screen.dart';
import '../trips/trips_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _db = DatabaseService();
  late final _listings = _db.watchAdminStays();
  late final _verifications = _db.watchPendingVerifications();
  late final _accounts = _db.watchAdminAccounts();
  bool _busy = false;

  Future<void> _decide(
    String title,
    String action,
    Map<String, Object?> fields,
  ) async {
    if (_busy) return;
    final proceed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (proceed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await _db.perform(action, fields);
    } catch (error) {
      if (mounted) showOperationError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('BookMe administration'),
          actions: [
            IconButton(
              tooltip: 'Sign out',
              icon: const Icon(Icons.logout),
              onPressed: () async {
                try {
                  await AuthService().signOut();
                } catch (error) {
                  if (context.mounted) showOperationError(context, error);
                }
              },
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Listings'),
              Tab(text: 'Reservations'),
              Tab(text: 'Student requests'),
              Tab(text: 'Accounts'),
            ],
          ),
        ),
        body: Column(
          children: [
            if (_busy) const LinearProgressIndicator(),
            Expanded(
              child: TabBarView(
                children: [
                  DataPanel(
                    stream: _listings,
                    content: (context, items) {
                      if (items.isEmpty) {
                        return const Center(
                          child: Text('No listings have been submitted.'),
                        );
                      }
                      return ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          final stay = items[index];
                          return Card(
                            child: Column(
                              children: [
                                ListTile(
                                  title: Text(stay.name),
                                  subtitle: Text(
                                    '${stay.city} · ${stay.approval}',
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => StayDetailScreen(
                                        stay: stay,
                                        allowReservation: false,
                                      ),
                                    ),
                                  ),
                                ),
                                if (stay.approval == 'pending' ||
                                    stay.approval == 'published')
                                  OverflowBar(
                                    alignment: MainAxisAlignment.end,
                                    children: [
                                      for (final (decision, label)
                                          in stay.approval == 'pending'
                                              ? [
                                                  ('rejected', 'Reject'),
                                                  ('published', 'Publish'),
                                                ]
                                              : [('archived', 'Unpublish')])
                                        TextButton(
                                          onPressed: _busy
                                              ? null
                                              : () => _decide(
                                                  '$label ${stay.name}?',
                                                  'decideListing',
                                                  {
                                                    'listingId': stay.id,
                                                    'decision': decision,
                                                  },
                                                ),
                                          child: Text(label),
                                        ),
                                    ],
                                  ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
                  const TripsScreen(admin: true),
                  DataPanel(
                    stream: _verifications,
                    content: (context, snapshot) {
                      if (snapshot.docs.isEmpty) {
                        return const Center(
                          child: Text('No pending student requests.'),
                        );
                      }
                      return ListView(
                        padding: const EdgeInsets.all(12),
                        children: [
                          for (final request in snapshot.docs)
                            Card(
                              child: Column(
                                children: [
                                  ListTile(
                                    title: Text(
                                      '${request['name']} · ${request['university']}',
                                    ),
                                    subtitle: Text(
                                      '${request['studentEmail']}\nStudent ID ${request['idNumber']}',
                                    ),
                                    isThreeLine: true,
                                  ),
                                  OverflowBar(
                                    alignment: MainAxisAlignment.end,
                                    children: [
                                      for (final (approved, label) in [
                                        (false, 'Reject'),
                                        (true, 'Approve'),
                                      ])
                                        TextButton(
                                          onPressed: _busy
                                              ? null
                                              : () => _decide(
                                                  '$label this student request?',
                                                  'decideVerification',
                                                  {
                                                    'userId': request.id,
                                                    'approve': approved,
                                                  },
                                                ),
                                          child: Text(label),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  DataPanel(
                    stream: _accounts,
                    content: (context, accounts) {
                      if (accounts.isEmpty) {
                        return const Center(
                          child: Text('No account profiles.'),
                        );
                      }
                      return ListView(
                        children: [
                          for (final account in accounts)
                            ListTile(
                              title: Text(account.name),
                              subtitle: Text(account.email),
                              trailing: account.isHost
                                  ? const Text('Host')
                                  : null,
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
