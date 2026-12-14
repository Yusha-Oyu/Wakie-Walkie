import 'dart:ui' show Color;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class AlarmScheduler {
  AlarmScheduler._();
  static final AlarmScheduler I = AlarmScheduler._();

  final FlutterLocalNotificationsPlugin _fln =
      FlutterLocalNotificationsPlugin();

  // Same coral accent as RingingScreen and HomePage
  static const Color _hot = Color(0xFFFF6B4A);

  static const String _title = 'Wake up! Walk to stop';
  static const String _body = 'Tap to open Wakie Walkie and start walking.';

  Future<void> init() async {
    // Init timezone
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation(tz.local.name));

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();

    const settings = InitializationSettings(android: android, iOS: ios);

    await _fln.initialize(
      settings,
      onDidReceiveBackgroundNotificationResponse: (resp) {},
    );
  }

  /// One look for every alarm notification, so both schedulers match.
  NotificationDetails _details() {
    const androidDetails = AndroidNotificationDetails(
      'alarm_channel',
      'Alarms',
      channelDescription: 'Channel for Alarm notifications',
      importance: Importance.max,
      priority: Priority.max,
      fullScreenIntent: true,
      category: AndroidNotificationCategory.alarm, // treated as an alarm, not a message
      visibility: NotificationVisibility.public, // readable on the lock screen
      color: _hot, // coral icon and app name
      ongoing: true, // can't be swiped away
      autoCancel: false,
      ticker: _title,
      styleInformation: BigTextStyleInformation(
        _body,
        contentTitle: _title,
      ),
    );

    const iosDetails = DarwinNotificationDetails(
      // Only works if you added the sound file to iOS correctly
      sound: 'alarm_sound.aiff',
      presentSound: true,
      interruptionLevel: InterruptionLevel.timeSensitive,
    );

    return const NotificationDetails(android: androidDetails, iOS: iosDetails);
  }

  /// One-time alarm (default)
  Future<void> scheduleAlarm({
    required int id,
    String title = _title,
    String body = _body,
    required tz.TZDateTime when,
  }) async {
    await _fln.zonedSchedule(
      id,
      title,
      body,
      when,
      _details(),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: 'alarm:$id',
    );
  }

  /// Daily repeating alarm at the same time
  Future<void> scheduleDailyAlarm({
    required int id,
    String title = _title,
    String body = _body,
    required tz.TZDateTime firstTime,
  }) async {
    await _fln.zonedSchedule(
      id,
      title,
      body,
      firstTime,
      _details(),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: 'alarm:$id',
    );
  }

  Future<void> cancel(int id) => _fln.cancel(id);
}