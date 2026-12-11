import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/logging/problem_log.dart';
import '../application/reminders.dart';

/// Reminders as local notifications on Android and Windows, through
/// `flutter_local_notifications` (ADR-031).
///
/// - Times are absolute instants (UTC), computed from local wall-clock
///   times when planned; the app replans on every start and resume, so a
///   time zone change is picked up then. No time zone database needed.
/// - Android: inexact delivery (no exact-alarm permission; a reminder can
///   arrive a few minutes late), private on the lock screen, rescheduled
///   by the plugin after a reboot.
/// - Windows: scheduled toasts kept by the operating system, delivered
///   even when Centsy is closed.
final class NotificationReminderScheduler implements ReminderScheduler {
  NotificationReminderScheduler([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final _opened = StreamController<String>.broadcast();
  Future<bool>? _ready;

  /// What is currently scheduled by this run of the app; an identical
  /// plan is not rescheduled.
  List<ReminderNotification>? _scheduled;

  static const _channelId = 'recurring_reminders';
  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'Reminders',
      channelDescription: 'Bills, card payments and other items coming up',
      // Amounts stay off the lock screen unless the user allows it.
      visibility: NotificationVisibility.private,
      // White on transparent: Android draws a small icon as a silhouette,
      // and the full-colour launcher icon became a grey square (M7.5).
      icon: '@drawable/ic_notification',
    ),
    windows: WindowsNotificationDetails(),
  );

  Future<bool> _init() => _ready ??= _plugin
      .initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@drawable/ic_notification'),
          windows: WindowsInitializationSettings(
            appName: 'Centsy',
            appUserModelId: 'Centsy.Centsy',
            guid: '6d380417-60a2-4fc7-97d7-83f438e18f34',
          ),
        ),
        onDidReceiveNotificationResponse: (response) {
          final id = response.payload;
          if (id != null && id.isNotEmpty) _opened.add(id);
        },
      )
      .then((ok) => ok ?? false);

  @override
  Future<void> schedule(List<ReminderNotification> reminders) async {
    if (listEquals(_scheduled, reminders)) return;
    try {
      if (!await _init()) return;
      for (final pending in await _plugin.pendingNotificationRequests()) {
        await _plugin.cancel(id: pending.id);
      }
      _scheduled = null;
      final now = DateTime.now();
      for (final r in reminders) {
        // Windows refuses times in the past; planning already drops them,
        // but time moves on while this loop runs.
        if (!r.at.isAfter(now)) continue;
        await _plugin.zonedSchedule(
          id: r.id,
          scheduledDate: tz.TZDateTime.from(r.at, tz.UTC),
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: r.title,
          body: r.body,
          payload: r.payload,
        );
      }
      _scheduled = List.unmodifiable(reminders);
    } catch (e, stack) {
      // Reminders are a convenience: never break the app over them. The
      // next start, resume or template change tries again.
      logProblem('Scheduling reminders failed', e, stack);
    }
  }

  @override
  Future<bool> requestPermission() async {
    try {
      if (!await _init()) return false;
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android == null) return true; // Windows: no permission needed.
      return await android.requestNotificationsPermission() ?? false;
    } catch (e) {
      logProblem('Notification permission request failed', e);
      return false;
    }
  }

  @override
  Stream<String> get opened => _opened.stream;

  @override
  Future<String?> launchedFrom() async {
    try {
      if (!await _init()) return null;
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch == null || !launch.didNotificationLaunchApp) return null;
      final id = launch.notificationResponse?.payload;
      return id == null || id.isEmpty ? null : id;
    } catch (e) {
      logProblem('Reading the launch notification failed', e);
      return null;
    }
  }
}
