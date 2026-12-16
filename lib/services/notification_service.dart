import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'auth_service.dart';

/// Where a notification points: `booking`, `stay` or `verification`.
class NotificationTarget {
  final String type;
  final String id;
  const NotificationTarget(this.type, this.id);

  String get payload => '$type|$id';

  static NotificationTarget? parse(String? payload) {
    if (payload == null) return null;
    final split = payload.indexOf('|');
    if (split <= 0 || split == payload.length - 1) return null;
    return NotificationTarget(
      payload.substring(0, split),
      payload.substring(split + 1),
    );
  }
}

/// In-app unread badge, phone notifications and announcement topics.
///
/// There is no server: while the signed-in user's app process is alive (open
/// or in the background) it listens to users/{uid}/notifications and shows a
/// phone notification for each new unread document. A device whose app was
/// closed gets nothing until it is opened again. Announcements sent from the
/// Firebase console reach every device through the FCM topics `all` and
/// `hosts`.
class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();

  /// Unread notifications among the 50 most recent (drives the bell badge).
  final unread = ValueNotifier<int>(0);

  /// Called when the user taps a notification; set by the app.
  void Function(NotificationTarget target)? onOpen;

  static const _channelId = 'bookme_updates';
  static const topicAll = 'all';
  static const topicHosts = 'hosts';
  static const _window = 50;

  final _plugin = FlutterLocalNotificationsPlugin();
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _watch;
  StreamSubscription<RemoteMessage>? _announcements;
  String? _uid;
  bool _isHost = false;
  bool _topicsDirty = true;
  bool _pluginReady = false;
  bool _synced = false;
  final _seen = <String>{};
  NotificationTarget? _launchTarget;

  static bool get _phone =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Follows sign-in and sign-out. Call once after Firebase is initialised.
  void attach(AuthService auth) {
    auth.addListener(() => _sync(auth));
    _sync(auth);
  }

  void _sync(AuthService auth) {
    final user = auth.currentUser;
    final uid = user == null || auth.isAdmin ? null : user.id;
    if (uid != _uid) {
      _stop();
      _uid = uid;
      _isHost = false;
      _topicsDirty = true;
      if (uid != null) _start(uid);
    }
    if (uid != null &&
        user != null &&
        (user.isHost != _isHost || _topicsDirty)) {
      _isHost = user.isHost;
      _topicsDirty = false;
      unawaited(_subscribeTopics(user.isHost));
    }
  }

  Future<void> _start(String uid) async {
    _synced = false;
    _seen.clear();
    if (_phone) await _initPlugin();
    if (_uid != uid) return;
    _watch = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .limit(_window)
        .snapshots()
        .listen(_onSnapshot, onError: (Object _) {});
  }

  void _onSnapshot(QuerySnapshot<Map<String, dynamic>> snapshot) {
    unread.value = snapshot.docs
        .where((doc) => doc.data()['read'] != true)
        .length;
    if (!_synced) {
      // Notifications that already exist are not announced again.
      if (snapshot.metadata.isFromCache) return;
      _seen.addAll(snapshot.docs.map((doc) => doc.id));
      _synced = true;
      final launch = _launchTarget;
      if (launch != null) {
        _launchTarget = null;
        onOpen?.call(launch);
      }
      return;
    }
    for (final change in snapshot.docChanges) {
      final doc = change.doc;
      // Documents this device just wrote itself are not announced.
      if (change.type != DocumentChangeType.added ||
          doc.metadata.hasPendingWrites ||
          !_seen.add(doc.id)) {
        continue;
      }
      final data = doc.data();
      if (data == null || data['read'] == true) continue;
      final ref = data['ref'];
      final target = ref is Map
          ? NotificationTarget('${ref['type']}', '${ref['id']}')
          : null;
      unawaited(
        _show(
          doc.id.hashCode & 0x7fffffff,
          data['title'] as String? ?? 'BookMe',
          data['message'] as String? ?? '',
          target?.payload,
        ),
      );
    }
  }

  Future<void> _initPlugin() async {
    if (_pluginReady) {
      await _askPermission();
      return;
    }
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
        onDidReceiveNotificationResponse: (response) =>
            _tapped(NotificationTarget.parse(response.payload)),
      );
      _pluginReady = true;
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        _launchTarget = NotificationTarget.parse(
          launch?.notificationResponse?.payload,
        );
      }
      await _askPermission();
      _announcements ??= FirebaseMessaging.onMessage.listen((message) {
        final notice = message.notification;
        if (notice == null) return;
        unawaited(
          _show(
            message.hashCode & 0x7fffffff,
            notice.title ?? 'BookMe',
            notice.body ?? '',
            null,
          ),
        );
      });
    } on Exception {
      // Notifications are optional: the in-app list keeps working.
    }
  }

  /// Android 13+ asks for POST_NOTIFICATIONS; iOS asks for its permissions.
  Future<void> _askPermission() async {
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);
    } on Exception {
      // The user can enable notifications later in system settings.
    }
  }

  Future<void> _show(int id, String title, String body, String? payload) async {
    if (!_pluginReady) return;
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        payload: payload,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            'Reservations and listings',
            channelDescription:
                'Updates about your reservations, listings and requests',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
    } on Exception {
      // Ignore: the notification is also in the in-app list.
    }
  }

  void _tapped(NotificationTarget? target) {
    if (target != null) onOpen?.call(target);
  }

  Future<void> _subscribeTopics(bool host) async {
    if (!_phone) return;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.subscribeToTopic(topicAll);
      if (host) {
        await messaging.subscribeToTopic(topicHosts);
      } else {
        await messaging.unsubscribeFromTopic(topicHosts);
      }
    } on Exception {
      // Announcements are optional; the next sign-in tries again.
    }
  }

  void _stop() {
    final hadAccount = _uid != null;
    _watch?.cancel();
    _watch = null;
    _synced = false;
    _seen.clear();
    unread.value = 0;
    if (hadAccount && _phone) {
      unawaited(_plugin.cancelAll().catchError((Object _) {}));
      unawaited(_unsubscribeTopics());
    }
  }

  Future<void> _unsubscribeTopics() async {
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.unsubscribeFromTopic(topicAll);
      await messaging.unsubscribeFromTopic(topicHosts);
    } on Exception {
      // Best effort.
    }
  }
}
