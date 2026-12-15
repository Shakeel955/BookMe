import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class NotificationItem {
  final String title;
  final String body;
  final String time;
  final IconData icon;
  final bool isRead;

  NotificationItem({
    required this.title,
    required this.body,
    required this.time,
    required this.icon,
    this.isRead = false,
  });
}

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final List<NotificationItem> notifications = [
      NotificationItem(
        title: 'Student ID Verified! 🎉',
        body: 'Your student ID has been approved. Enjoy 10% off stays of 3+ nights!',
        time: '2 hours ago',
        icon: Icons.verified_rounded,
      ),
      NotificationItem(
        title: 'Upcoming Trip Reminder',
        body: 'Your check-in at Scholar\'s Haven Boys Hostel is in 3 days.',
        time: '1 day ago',
        icon: Icons.calendar_today_rounded,
      ),
      NotificationItem(
        title: 'Price Drop Alert 💰',
        body: 'Capital Crest Guest House dropped rates by PKR 1,000 for this weekend.',
        time: '3 days ago',
        icon: Icons.local_offer_rounded,
      ),
    ];

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: const Text('Notifications')),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: notifications.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final item = notifications[index];
          return Card(
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(
                  color: AppTheme.primaryLight,
                  shape: BoxShape.circle,
                ),
                child: Icon(item.icon, color: AppTheme.primary, size: 24),
              ),
              title: Text(
                item.title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.body,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.time,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
