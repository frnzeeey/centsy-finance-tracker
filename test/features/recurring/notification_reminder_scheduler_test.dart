import 'package:centsy_finance_tracker/features/recurring/application/reminders.dart';
import 'package:centsy_finance_tracker/features/recurring/data/notification_reminder_scheduler.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

/// Android's permission prompt, answered with [answer] (or throwing).
final class _FakeAndroid extends AndroidFlutterLocalNotificationsPlugin {
  _FakeAndroid(this.answer, {this.fails = false});
  final bool? answer;
  final bool fails;

  @override
  Future<bool?> requestNotificationsPermission() async {
    if (fails) throw StateError('no activity');
    return answer;
  }
}

/// The plugin, recording calls; the operating system's pending list is
/// [pending].
final class _FakePlugin implements FlutterLocalNotificationsPlugin {
  bool? initResult = true;
  Object? platform;
  bool failSchedule = false;
  bool failLaunch = false;
  NotificationAppLaunchDetails? launch;

  var inits = 0;
  final pending = <int, String>{};
  final calls = <String>[];
  DidReceiveNotificationResponseCallback? onTap;

  @override
  Future<bool?> initialize({
    required InitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
    onDidReceiveBackgroundNotificationResponse,
  }) async {
    inits++;
    expect(settings.android, isNotNull);
    expect(settings.windows?.appName, 'Centsy');
    onTap = onDidReceiveNotificationResponse;
    return initResult;
  }

  @override
  Future<List<PendingNotificationRequest>>
  pendingNotificationRequests() async => [
    for (final e in pending.entries)
      PendingNotificationRequest(e.key, e.value, null, null),
  ];

  @override
  Future<void> cancel({required int id, String? tag}) async {
    calls.add('cancel $id');
    pending.remove(id);
  }

  @override
  Future<void> zonedSchedule({
    required int id,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode androidScheduleMode,
    String? title,
    String? body,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    if (failSchedule) throw StateError('os refused');
    expect(scheduledDate.location, tz.UTC);
    expect(androidScheduleMode, AndroidScheduleMode.inexactAllowWhileIdle);
    expect(
      notificationDetails.android?.visibility,
      NotificationVisibility.private,
    );
    calls.add(
      'schedule $id ${scheduledDate.toUtc().millisecondsSinceEpoch} '
      '$title|$body|$payload',
    );
    pending[id] = title ?? '';
  }

  @override
  T? resolvePlatformSpecificImplementation<
    T extends FlutterLocalNotificationsPlatform
  >() {
    final p = platform;
    return p is T ? p : null;
  }

  @override
  Future<NotificationAppLaunchDetails?>
  getNotificationAppLaunchDetails() async {
    if (failLaunch) throw StateError('unavailable');
    return launch;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakePlugin plugin;
  late NotificationReminderScheduler scheduler;
  final soon = DateTime.now().add(const Duration(days: 1));

  ReminderNotification reminder(int id, {DateTime? at, String body = 'b'}) =>
      ReminderNotification(
        id: id,
        at: at ?? soon,
        title: 'T$id',
        body: body,
        templateId: 'tpl$id',
      );

  setUp(() {
    plugin = _FakePlugin();
    scheduler = NotificationReminderScheduler(plugin);
  });

  test(
    'schedules the plan as UTC instants, replacing what was pending',
    () async {
      plugin.pending[7] = 'left over from last run';
      final past = DateTime.now().subtract(const Duration(minutes: 1));
      await scheduler.schedule([reminder(1), reminder(2, at: past)]);
      expect(plugin.calls, [
        'cancel 7',
        'schedule 1 ${soon.toUtc().millisecondsSinceEpoch} T1|b|tpl1',
      ]);
      expect(plugin.inits, 1);
    },
  );

  test('the same plan again changes nothing; a new one replaces it', () async {
    await scheduler.schedule([reminder(1)]);
    plugin.calls.clear();
    await scheduler.schedule([reminder(1)]);
    expect(plugin.calls, isEmpty);
    await scheduler.schedule([reminder(1, body: 'new'), reminder(3)]);
    expect(plugin.calls, [
      'cancel 1',
      'schedule 1 ${soon.toUtc().millisecondsSinceEpoch} T1|new|tpl1',
      'schedule 3 ${soon.toUtc().millisecondsSinceEpoch} T3|b|tpl3',
    ]);
    expect(plugin.inits, 1);
  });

  test('a failure is swallowed and the plan retried next time', () async {
    plugin.failSchedule = true;
    await scheduler.schedule([reminder(1)]);
    expect(plugin.pending, isEmpty);
    plugin.failSchedule = false;
    await scheduler.schedule([reminder(1)]);
    expect(plugin.pending.keys, [1]);
  });

  test('not initialised: nothing scheduled, nothing allowed', () async {
    plugin.initResult = null;
    await scheduler.schedule([reminder(1)]);
    expect(plugin.calls, isEmpty);
    expect(await scheduler.requestPermission(), isFalse);
    expect(await scheduler.launchedFrom(), isNull);
  });

  test('permission: Windows needs none; Android asks', () async {
    expect(await scheduler.requestPermission(), isTrue);
    plugin.platform = _FakeAndroid(true);
    expect(await scheduler.requestPermission(), isTrue);
    plugin.platform = _FakeAndroid(false);
    expect(await scheduler.requestPermission(), isFalse);
    plugin.platform = _FakeAndroid(null);
    expect(await scheduler.requestPermission(), isFalse);
    plugin.platform = _FakeAndroid(true, fails: true);
    expect(await scheduler.requestPermission(), isFalse);
  });

  test('a tapped reminder reports its template', () async {
    final opened = <String>[];
    scheduler.opened.listen(opened.add);
    await scheduler.requestPermission(); // initialises
    NotificationResponse response(String? payload) => NotificationResponse(
      notificationResponseType: NotificationResponseType.selectedNotification,
      payload: payload,
    );
    plugin.onTap!(response('tpl1'));
    plugin.onTap!(response(null));
    plugin.onTap!(response(''));
    await Future<void>.delayed(Duration.zero);
    expect(opened, ['tpl1']);
  });

  test('the reminder that launched the app', () async {
    expect(await scheduler.launchedFrom(), isNull);
    plugin.launch = const NotificationAppLaunchDetails(false);
    expect(await scheduler.launchedFrom(), isNull);
    plugin.launch = const NotificationAppLaunchDetails(
      true,
      notificationResponse: NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        payload: 'tpl9',
      ),
    );
    expect(await scheduler.launchedFrom(), 'tpl9');
    plugin.launch = const NotificationAppLaunchDetails(
      true,
      notificationResponse: NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        payload: '',
      ),
    );
    expect(await scheduler.launchedFrom(), isNull);
    plugin.failLaunch = true;
    expect(await scheduler.launchedFrom(), isNull);
  });
}
