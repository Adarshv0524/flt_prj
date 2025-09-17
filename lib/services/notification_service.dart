import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService extends ChangeNotifier {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;

  // Initialize notifications
  Future<void> initialize() async {
    if (_isInitialized) return;

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    await _notificationsPlugin.initialize(initSettings);
    _isInitialized = true;
    debugPrint('Notification service initialized');
  }

  // Show permission reminder notification
  Future<void> showPermissionReminderNotification({
    required String title,
    required String body,
  }) async {
    if (!_isInitialized) await initialize();

    const androidDetails = AndroidNotificationDetails(
      'tarang_permissions',
      'Permission Reminders',
      channelDescription: 'Notifications for permission requirements',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      autoCancel: true,
      icon: '@mipmap/ic_launcher',
    );

    const notificationDetails = NotificationDetails(android: androidDetails);

    await _notificationsPlugin.show(
      2001,
      title,
      body,
      notificationDetails,
    );
  }

  // Show session started notification
  Future<void> showSessionStartedNotification({
    required String adminName,
    required String sessionType,
  }) async {
    if (!_isInitialized) await initialize();

    const androidDetails = AndroidNotificationDetails(
      'tarang_sessions',
      'Remote Sessions',
      channelDescription: 'Notifications for active remote sessions',
      importance: Importance.high,
      priority: Priority.high,
      ongoing: true,
      autoCancel: false,
      icon: '@mipmap/ic_launcher',
    );

    const notificationDetails = NotificationDetails(android: androidDetails);

    await _notificationsPlugin.show(
      1001,
      'Remote Session Active',
      '$adminName is viewing your $sessionType',
      notificationDetails,
    );
  }

  // Show session ended notification
  Future<void> showSessionEndedNotification() async {
    await _notificationsPlugin.cancel(1001);

    const androidDetails = AndroidNotificationDetails(
      'tarang_sessions',
      'Remote Sessions',
      channelDescription: 'Notifications for remote sessions',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      autoCancel: true,
    );

    const notificationDetails = NotificationDetails(android: androidDetails);

    await _notificationsPlugin.show(
      1002,
      'Remote Session Ended',
      'The admin has disconnected from your device',
      notificationDetails,
    );
  }

  // Clear all session notifications
  Future<void> clearSessionNotifications() async {
    await _notificationsPlugin.cancel(1001);
    await _notificationsPlugin.cancel(1002);
  }
}
