import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/features/accounts/presentation/card_view_model.dart';
import 'package:centsy_finance_tracker/features/transactions/presentation/add_transaction_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/fake_reminder_scheduler.dart';
import '../../support/sample_cards.dart';

Money php(int minor) => Money(minor, Currencies.php);
CalendarDate d(int m, int day) => CalendarDate(2026, m, day);

/// Credit card screens (M4.2b): the card page's statement and payment,
/// Pay with what is due, and the form's statement day and reminder.
void main() {
  group('card wording', () {
    final today = d(11, 21);
    CardStatus status({
      int owed = 700000,
      int? atStatement = 880000,
      int credited = 300000,
      int? dueDay = 25,
      int? statementDay = 5,
      CalendarDate? on,
    }) => CardCalculator.status(
      owed: php(owed),
      today: on ?? today,
      statementDay: statementDay,
      dueDay: dueDay,
      owedAtStatement: atStatement == null ? null : php(atStatement),
      creditedSinceStatement: atStatement == null ? null : php(credited),
    );

    test('payment: due, overdue, paid in full, nothing to pay', () {
      expect(cardPaymentText(status()), 'Payment due Nov 25 (in 4 days)');
      expect(
        cardPaymentText(status(on: d(11, 27))),
        'Payment overdue: was due Nov 25',
      );
      expect(cardPaymentText(status(credited: 880000)), 'Paid in full');
      expect(
        cardPaymentText(status(atStatement: -100, credited: 0)),
        'Nothing to pay',
      );
      expect(
        cardPaymentText(status(atStatement: null, statementDay: null)),
        'Payment due Nov 25 (in 4 days)',
      );
      expect(
        cardPaymentText(status(owed: 0, atStatement: null, statementDay: null)),
        'Nothing to pay',
      );
      expect(
        cardPaymentText(
          status(atStatement: null, statementDay: null, dueDay: null),
        ),
        isNull,
      );
      expect(cardPaymentText(status(dueDay: null)), isNull);
    });

    test('statement caption', () {
      expect(
        cardStatementCaption(status()),
        'Statement of Nov 5 · next on Dec 5',
      );
      expect(
        cardStatementCaption(status(atStatement: null)),
        'First statement on Dec 5',
      );
      expect(
        cardStatementCaption(status(atStatement: null, statementDay: null)),
        isNull,
      );
    });

    test('Pay fills in what is due, or nothing', () {
      expect(cardPayAmount(status()), php(580000));
      expect(cardPayAmount(status(credited: 880000)), isNull);
      expect(cardPayAmount(null), isNull);
    });

    test('pay location carries the card and amount', () {
      final location = payIntoLocation('c1', amount: php(580000));
      final uri = Uri.parse(location);
      expect(uri.path, '/add');
      expect(uri.queryParameters['kind'], 'transfer');
      expect(uri.queryParameters['to'], 'c1');
      expect(amountFromQuery(uri.queryParameters), php(580000));
      expect(
        Uri.parse(payIntoLocation('c1')).queryParameters['amount'],
        isNull,
      );
      expect(amountFromQuery({'amount': '-5', 'currency': 'PHP'}), isNull);
      expect(amountFromQuery({'amount': '5', 'currency': 'XXX'}), isNull);
      expect(amountFromQuery({'amount': '5'}), isNull);
    });
  });

  group('screens', () {
    late SeededApp app;
    late String cardId;
    late FakeReminderScheduler reminders;

    /// [location] may name the sample card as `{card}`.
    Future<void> pump(WidgetTester tester, {String? location}) async {
      tester.view
        ..physicalSize = const Size(390, 2000)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      app = await SeededApp.create();
      cardId = await seedSampleCard(app);
      reminders = FakeReminderScheduler();
      final container = ProviderContainer(
        overrides: appOverrides(
          app.db,
          location: (location ?? '/accounts/{card}').replaceAll(
            '{card}',
            cardId,
          ),
          reminders: reminders,
        ),
      );
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        container.dispose();
        await app.db.close();
      });
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const CentsyApp(),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    Future<AccountRow> row(String name) => (app.db.select(
      app.db.accountTable,
    )..where((a) => a.name.equals(name))).getSingle();

    testWidgets('the card page: credit, statement, what is left and when', (
      tester,
    ) async {
      await pump(tester);
      expect(find.widgetWithText(AppBar, 'Metrobank Visa'), findsOneWidget);
      for (final text in [
        'Available credit',
        '₱23,000.00',
        'Credit limit',
        'Statement balance',
        '₱8,800.00',
        'Left to pay',
        '₱5,800.00',
        'Payment due Nov 25 (in 4 days)',
        'Statement of Nov 5 · next on Dec 5',
      ]) {
        expect(find.text(text), findsWidgets, reason: text);
      }
    });

    testWidgets('Pay opens a transfer to the card with what is due; once '
        'saved, the statement is paid in full', (tester) async {
      await pump(tester);
      await tap(tester, find.widgetWithText(OutlinedButton, 'Pay'));
      expect(find.text('New transaction'), findsOneWidget);
      expect(find.text('Metrobank Visa'), findsWidgets);
      expect(find.text('5800.00'), findsOneWidget);
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(find.text('Paid in full'), findsOneWidget);
      expect(find.text('Left to pay'), findsOneWidget);
      // A card payment, never spending (R-02).
      final types = await app.db
          .customSelect(
            "SELECT COUNT(*) AS n FROM transactions WHERE type = 'card_payment'",
          )
          .getSingle();
      // The sample BDO card's payment, the seeded one, and this one.
      expect(types.read<int>('n'), 3);
    });

    testWidgets('editing: statement day and reminder are saved; the '
        'reminder needs a due day', (tester) async {
      await pump(tester, location: '/accounts/{card}/edit');
      expect(find.text('Day 5'), findsOneWidget);
      expect(find.text('Day 25'), findsOneWidget);
      expect(find.text('3 days before'), findsOneWidget);

      await tap(tester, find.byKey(const ValueKey('statementDay')));
      await tap(tester, find.text('Day 31 (or the last day)').last);
      await tap(tester, find.byKey(const ValueKey('cardReminder')));
      await tap(tester, find.text('1 week before').last);
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      final saved = await row('Metrobank Visa');
      expect(saved.statementDay, 31);
      expect(saved.dueReminderDays, 7);
      expect(reminders.permissionRequests, 1);
    });

    testWidgets('a new card with statement day, due day and reminder', (
      tester,
    ) async {
      await pump(tester, location: '/accounts/new');
      await tap(tester, find.text('Credit card'));
      expect(find.text('Set a due day to get a reminder.'), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('statementDay')));
      await tap(tester, find.text('Day 20').last);
      await tap(tester, find.byKey(const ValueKey('dueDay')));
      await tap(tester, find.text('Day 10').last);
      expect(find.text('No reminder.'), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('cardReminder')));
      await tap(tester, find.text('2 days before').last);
      expect(
        find.text(
          'A notification at 9:00 AM that day, while something is still due.',
        ),
        findsOneWidget,
      );
      await tap(tester, find.widgetWithText(FilledButton, 'Add account'));
      final saved = await row('Credit card');
      expect(saved.statementDay, 20);
      expect(saved.dueDay, 10);
      expect(saved.dueReminderDays, 2);
    });

    testWidgets('clearing the due day turns the reminder off', (tester) async {
      await pump(tester, location: '/accounts/{card}/edit');
      await tap(tester, find.byKey(const ValueKey('dueDay')));
      await tap(tester, find.text('None').last);
      expect(find.text('Set a due day to get a reminder.'), findsOneWidget);
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      final saved = await row('Metrobank Visa');
      expect(saved.dueDay, isNull);
      expect(saved.dueReminderDays, isNull);
      expect(reminders.permissionRequests, 0);
    });
  });
}
