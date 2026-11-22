// On-device check of recurring reminders through the real notification
// plugin (Android / Windows): scheduling reaches the operating system,
// replanning replaces rather than duplicates, and an empty plan clears
// everything. Times are days ahead, so nothing pops up while it runs.
//   flutter test integration_test/reminders_test.dart -d windows
import 'package:centsy_finance_tracker/features/recurring/application/reminders.dart';
import 'package:centsy_finance_tracker/features/recurring/data/notification_reminder_scheduler.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('reminders reach the OS, are replaced, and are cleared', (
    tester,
  ) async {
    final scheduler = NotificationReminderScheduler();
    // The plugin is a singleton: this reads what the scheduler wrote.
    final os = FlutterLocalNotificationsPlugin();
    final base = DateTime.now().add(const Duration(days: 2));
    ReminderNotification reminder(int id, String body, {int days = 0}) =>
        ReminderNotification(
          id: id,
          at: base.add(Duration(days: days)),
          title: 'Centsy test reminder',
          body: body,
          templateId: 'test-$id',
        );
    // Ids only: Windows does not report payloads of pending toasts.
    Future<Set<int>> pending() async => {
      for (final p in await os.pendingNotificationRequests()) p.id,
    };

    try {
      await scheduler.schedule([
        reminder(1001, 'first'),
        reminder(1002, 'second', days: 1),
      ]);
      expect(await pending(), {1001, 1002});

      // A new plan: one kept with new text, one dropped, one added.
      await scheduler.schedule([
        reminder(1001, 'first, edited'),
        reminder(1003, 'third', days: 2),
      ]);
      expect(await pending(), {1001, 1003});
      final texts = {
        for (final p in await os.pendingNotificationRequests()) p.id: p.body,
      };
      debugPrint('REMINDERS pending=$texts');

      await scheduler.schedule(const []);
      expect(await pending(), isEmpty);
    } finally {
      for (final id in [1001, 1002, 1003]) {
        await os.cancel(id: id);
      }
    }
  });
}
