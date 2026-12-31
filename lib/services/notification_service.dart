import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const String dailyQuestionTopic = 'schaetz_daily_question';
  static const int eveningReminderId = 2100;
  static const String channelId = 'schaetzfrage_channel';
  static const String channelName = 'Schätzfrage Benachrichtigungen';

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize({
    void Function(String token)? onToken,
  }) async {
    if (_initialized || kIsWeb) return;
    _initialized = true;

    tz_data.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('Europe/Berlin'));
    } catch (_) {
      // Fallback to UTC if timezone database fails to resolve Europe/Berlin.
    }

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const settings = InitializationSettings(android: androidInit, iOS: iosInit);
    await _localNotifications.initialize(settings);

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();

    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      await messaging.subscribeToTopic(dailyQuestionTopic);

      final token = await messaging.getToken();
      if (token != null && onToken != null) {
        onToken(token);
      }
      messaging.onTokenRefresh.listen((newToken) {
        if (onToken != null) onToken(newToken);
      });

      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        final notification = message.notification;
        if (notification != null) {
          _showImmediateNotification(
            title: notification.title ?? 'Neue Schätzfrage!',
            body: notification.body ?? 'Die heutige Frage ist online.',
          );
        }
      });
    } catch (e) {
      debugPrint('FCM setup skipped: $e');
    }
  }

  Future<void> _showImmediateNotification({
    required String title,
    required String body,
  }) async {
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );
    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body,
      details,
    );
  }

  /// Schedules a 21:00 reminder if today's question is open and unanswered,
  /// or cancels it once the user has answered (or if no open question exists).
  Future<void> syncEveningReminder({
    required bool hasOpenUnansweredQuestionToday,
  }) async {
    if (kIsWeb || !_initialized) return;

    await _localNotifications.cancel(eveningReminderId);

    if (!hasOpenUnansweredQuestionToday) return;

    final now = tz.TZDateTime.now(tz.local);
    final reminderTime = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      21,
      0,
    );

    if (!reminderTime.isAfter(now)) return;

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );

    try {
      await _localNotifications.zonedSchedule(
        eveningReminderId,
        'Noch nicht getippt!',
        'Die heutige Schätzfrage wartet noch — du hast 5 Minuten nach dem Öffnen.',
        reminderTime,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (e) {
      debugPrint('Could not schedule 21:00 reminder: $e');
    }
  }
}
