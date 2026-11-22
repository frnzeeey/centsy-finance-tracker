import 'dart:async';

import 'package:centsy_finance_tracker/features/recurring/application/reminders.dart';

/// Records what the app schedules instead of touching the operating
/// system. [allowPermission] is the answer to a permission request;
/// [launchTemplate] pretends a reminder launched the app.
final class FakeReminderScheduler implements ReminderScheduler {
  FakeReminderScheduler({this.allowPermission = true, this.launchTemplate});

  bool allowPermission;
  String? launchTemplate;

  /// Every plan handed over, oldest first.
  final plans = <List<ReminderNotification>>[];
  var permissionRequests = 0;
  final _opened = StreamController<String>.broadcast();

  /// The latest plan (empty before the first).
  List<ReminderNotification> get current =>
      plans.isEmpty ? const [] : plans.last;

  /// Pretends the user tapped the reminder for [templateId].
  void tap(String templateId) => _opened.add(templateId);

  @override
  Future<void> schedule(List<ReminderNotification> reminders) async =>
      plans.add(reminders);

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return allowPermission;
  }

  @override
  Stream<String> get opened => _opened.stream;

  @override
  Future<String?> launchedFrom() async => launchTemplate;
}
