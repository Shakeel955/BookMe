import 'package:flutter/material.dart';

import '../../widgets/empty_state.dart';
import '../../services/database_service.dart';
import '../../services/notification_service.dart';
import '../notification_router.dart';
import '../../widgets/data_panel.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _db = DatabaseService();
  late final _notices = _db.watchNotifications();

  Future<void> _markRead(String id) async {
    try {
      await _db.markNoticeRead(id);
    } catch (error) {
      if (mounted) showOperationError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Mark all as read',
            icon: const Icon(Icons.done_all),
            onPressed: () async {
              try {
                await _db.markAllNoticesRead();
              } catch (error) {
                if (context.mounted) showOperationError(context, error);
              }
            },
          ),
        ],
      ),
      body: DataPanel(
        stream: _notices,
        content: (context, snapshot) {
          if (snapshot.docs.isEmpty) {
            return const EmptyState(message: 'You have no notifications.');
          }
          return ListView.separated(
            itemCount: snapshot.docs.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final notice = snapshot.docs[index];
              final data = notice.data();
              final read = data['read'] == true;
              return ListTile(
                leading: Badge(
                  isLabelVisible: !read,
                  smallSize: 10,
                  child: Icon(
                    read
                        ? Icons.notifications_outlined
                        : Icons.notifications_active,
                  ),
                ),
                tileColor: read
                    ? null
                    : Theme.of(context).colorScheme.primaryContainer
                          .withValues(alpha: 0.35),
                title: Text(data['title'] as String? ?? 'BookMe'),
                subtitle: Text(data['message'] as String? ?? ''),
                onTap: () {
                  if (!read) _markRead(notice.id);
                  final ref = data['ref'];
                  if (ref is Map) {
                    openNotificationTarget(
                      NotificationTarget('${ref['type']}', '${ref['id']}'),
                    );
                  }
                },
                trailing: read
                    ? null
                    : IconButton(
                        tooltip: 'Mark as read',
                        icon: const Icon(Icons.done),
                        onPressed: () => _markRead(notice.id),
                      ),
              );
            },
          );
        },
      ),
    );
  }
}
