import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../widgets/empty_state.dart';
import '../../models/stay_model.dart';
import '../../models/user_model.dart';
import '../../services/admin_repository.dart';
import '../../services/auth_service.dart';
import '../../services/database_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/data_panel.dart';
import '../../widgets/stat_tile.dart';
import '../../widgets/status_chip.dart';
import '../stay_details/stay_detail_screen.dart';
import 'review_moderation_screen.dart';
import '../trips/trips_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _db = DatabaseService();
  final _admin = AdminRepository();
  int _listingLimit = DatabaseService.pageSize;
  int _verificationLimit = DatabaseService.pageSize;
  int _accountLimit = DatabaseService.pageSize;
  late Stream<List<StayModel>> _listings = _db.watchAdminStays(
    limit: _listingLimit,
  );
  late Stream<QuerySnapshot<Map<String, dynamic>>> _verifications = _db
      .watchPendingVerifications(limit: _verificationLimit);
  late Stream<List<UserModel>> _accounts = _db.watchAdminAccounts(
    limit: _accountLimit,
  );
  late final Stream<Map<String, String>> _blocked = _db.watchBlockedUsers();
  bool _busy = false;

  Widget _loadMore(bool visible, VoidCallback onPressed) => visible
      ? Padding(
          padding: const EdgeInsets.all(8),
          child: TextButton(
            onPressed: onPressed,
            child: const Text('Load more'),
          ),
        )
      : const SizedBox.shrink();

  Future<void> _decide(String title, Future<void> Function() action) async {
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
      await action();
    } catch (error) {
      if (mounted) showOperationError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _block(UserModel account) async {
    final reason = TextEditingController();
    final proceed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Block ${account.name}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'They will not be able to make reservations, submit listings or '
              'change listings until you unblock them.',
            ),
            TextField(
              controller: reason,
              maxLength: 200,
              decoration: const InputDecoration(labelText: 'Reason (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Block'),
          ),
        ],
      ),
    );
    final text = reason.text;
    reason.dispose();
    if (proceed != true || !mounted) return;
    await _run(() => _admin.blockUser(account.id, reason: text));
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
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
                        return const EmptyState(
                          message: 'No listings have been submitted.',
                        );
                      }
                      final more = items.length >= _listingLimit;
                      return ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: items.length + 2,
                        itemBuilder: (context, position) {
                          if (position == 0) {
                            return Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.md,
                              ),
                              child: Row(
                                children: [
                                  StatTile(
                                    icon: Icons.hourglass_empty,
                                    label: 'Awaiting review',
                                    value:
                                        '${items.where((s) => s.approval == 'pending').length}',
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  StatTile(
                                    icon: Icons.check_circle_outline,
                                    label: 'Published',
                                    value:
                                        '${items.where((s) => s.approval == 'published').length}',
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  StatTile(
                                    icon: Icons.apartment_outlined,
                                    label: 'Listings loaded',
                                    value: '${items.length}',
                                  ),
                                ],
                              ),
                            );
                          }
                          final index = position - 1;
                          if (index == items.length) {
                            return _loadMore(more, () {
                              _listingLimit += DatabaseService.pageSize;
                              setState(() {
                                _listings = _db.watchAdminStays(
                                  limit: _listingLimit,
                                );
                              });
                            });
                          }
                          final stay = items[index];
                          return Card(
                            child: Column(
                              children: [
                                ListTile(
                                  title: Text(stay.name),
                                  subtitle: Wrap(
                                    spacing: 8,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(stay.city),
                                      StatusChip.listing(stay.approval),
                                    ],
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
                                      if (stay.approval == 'published')
                                        TextButton(
                                          onPressed: () => Navigator.of(context)
                                              .push(
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      ReviewModerationScreen(
                                                        stay: stay,
                                                      ),
                                                ),
                                              ),
                                          child: const Text('Reviews'),
                                        ),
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
                                                  () => _admin.decideListing(
                                                    stay.id,
                                                    decision,
                                                  ),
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
                        return const EmptyState(
                          message: 'No pending student requests.',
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
                                                  () =>
                                                      _admin.decideVerification(
                                                        request.id,
                                                        approve: approved,
                                                      ),
                                                ),
                                          child: Text(label),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          _loadMore(
                            snapshot.docs.length >= _verificationLimit,
                            () {
                              _verificationLimit += DatabaseService.pageSize;
                              setState(() {
                                _verifications = _db.watchPendingVerifications(
                                  limit: _verificationLimit,
                                );
                              });
                            },
                          ),
                        ],
                      );
                    },
                  ),
                  DataPanel(
                    stream: _accounts,
                    content: (context, accounts) {
                      if (accounts.isEmpty) {
                        return const EmptyState(
                          message: 'No account profiles.',
                        );
                      }
                      return StreamBuilder<Map<String, String>>(
                        stream: _blocked,
                        builder: (context, blockedSnapshot) {
                          final blocked =
                              blockedSnapshot.data ?? const <String, String>{};
                          final me = AuthService().currentUser?.id;
                          return ListView(
                            children: [
                              for (final account in accounts)
                                ListTile(
                                  title: Text(account.name),
                                  subtitle: Text(
                                    '${account.email}'
                                    '${account.isHost ? ' · Host' : ''}'
                                    '${blocked.containsKey(account.id) ? '\nBlocked'
                                              '${blocked[account.id]!.isEmpty ? '' : ': ${blocked[account.id]}'}' : ''}',
                                  ),
                                  isThreeLine: blocked.containsKey(account.id),
                                  trailing: account.id == me
                                      ? null
                                      : TextButton(
                                          onPressed: _busy
                                              ? null
                                              : blocked.containsKey(account.id)
                                              ? () => _decide(
                                                  'Unblock ${account.name}?',
                                                  () => _admin.unblockUser(
                                                    account.id,
                                                  ),
                                                )
                                              : () => _block(account),
                                          child: Text(
                                            blocked.containsKey(account.id)
                                                ? 'Unblock'
                                                : 'Block',
                                          ),
                                        ),
                                ),
                              _loadMore(accounts.length >= _accountLimit, () {
                                _accountLimit += DatabaseService.pageSize;
                                setState(() {
                                  _accounts = _db.watchAdminAccounts(
                                    limit: _accountLimit,
                                  );
                                });
                              }),
                            ],
                          );
                        },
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
