import 'dart:async';

import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_service.dart';
import 'package:centsy_finance_tracker/features/auth/presentation/account_screen.dart';
import 'package:centsy_finance_tracker/features/auth/presentation/privacy_notice.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/fake_auth_service.dart';

const phone = Size(390, 1800);

/// Settings → Account (M5.1b) in the running app, signing in against a
/// fake service: the privacy notice first, then the email, then the code.
void main() {
  late SeededApp app;
  late FakeAuthService auth;

  Future<void> pump(
    WidgetTester tester, {
    String location = accountPath,
    FakeAuthService? service,
    bool backend = true,
  }) async {
    tester.view
      ..physicalSize = phone
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    app = await SeededApp.create();
    auth = service ?? FakeAuthService();
    final container = ProviderContainer(
      overrides: appOverrides(
        app.db,
        location: location,
        auth: backend ? auth : null,
      ),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      auth.dispose();
      await app.db.close();
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CentsyApp()),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(TextField, label);

  Future<void> toEmail(WidgetTester tester) =>
      tap(tester, find.text(PrivacyNotice.agree));

  Future<void> toCode(
    WidgetTester tester, {
    String email = 'ana@mail.ph',
  }) async {
    await toEmail(tester);
    await tester.enterText(field('Email address'), email);
    await tap(tester, find.text('Send code'));
  }

  group('signed out', () {
    testWidgets('the privacy notice comes before anything is asked', (
      tester,
    ) async {
      await pump(tester);
      expect(find.widgetWithText(AppBar, 'Account'), findsOneWidget);
      expect(find.text(PrivacyNotice.title), findsOneWidget);
      expect(find.text(PrivacyNotice.intro), findsOneWidget);
      for (final p in PrivacyNotice.points) {
        expect(find.text(p.heading), findsOneWidget);
        expect(find.text(p.body), findsOneWidget);
      }
      expect(find.textContaining('RA 10173'), findsOneWidget);
      expect(field('Email address'), findsNothing);

      await toEmail(tester);
      expect(find.text(PrivacyNotice.title), findsNothing);
      expect(find.text('Sign in or create an account'), findsOneWidget);
      expect(field('Email address'), findsOneWidget);
      expect(auth.sentTo, isEmpty);
    });

    testWidgets('a mistyped address is caught before going online', (
      tester,
    ) async {
      await pump(tester);
      await toEmail(tester);
      await tester.enterText(field('Email address'), 'ana@mail');
      await tap(tester, find.text('Send code'));
      expect(
        find.text(authProblemMessage(AuthProblem.invalidEmail)),
        findsOneWidget,
      );
      expect(auth.sentTo, isEmpty);
      expect(find.text('Enter your code'), findsNothing);
    });

    testWidgets('signs in with the emailed code', (tester) async {
      await pump(tester);
      await toCode(tester, email: '  Ana@Mail.PH ');
      expect(auth.sentTo, ['ana@mail.ph']);
      expect(find.text('Enter your code'), findsOneWidget);
      expect(find.textContaining('We sent a code to ana@mail.ph'), findsOne);

      await tester.enterText(field('Code'), '654321');
      await tap(tester, find.text('Sign in'));
      expect(
        find.text(authProblemMessage(AuthProblem.wrongCode)),
        findsOneWidget,
      );
      expect(find.text('Enter your code'), findsOneWidget);

      await tester.enterText(field('Code'), '123 456');
      await tap(tester, find.text('Sign in'));
      expect(auth.tries, [
        ('ana@mail.ph', '654321'),
        ('ana@mail.ph', '123456'),
      ]);
      expect(find.text('Signed in as ana@mail.ph'), findsOneWidget);
      expect(find.widgetWithText(SectionCard, 'Signed in'), findsOneWidget);
      expect(find.text('ana@mail.ph'), findsOneWidget);
      expect(find.textContaining('Nothing is uploaded'), findsOneWidget);
    });

    testWidgets('a code that is not 6 to 10 digits is not sent', (
      tester,
    ) async {
      await pump(tester);
      await toCode(tester);
      await tester.enterText(field('Code'), '12345');
      await tap(tester, find.text('Sign in'));
      expect(find.text('Enter the code from the email.'), findsOneWidget);
      expect(auth.tries, isEmpty);
    });

    testWidgets('problems that are not about the typing are shown below', (
      tester,
    ) async {
      await pump(tester);
      await toEmail(tester);
      auth.sendProblem = AuthProblem.offline;
      await tester.enterText(field('Email address'), 'ana@mail.ph');
      await tap(tester, find.text('Send code'));
      expect(find.text(authProblemMessage(AuthProblem.offline)), findsOne);
      expect(find.text('Enter your code'), findsNothing);

      // Trying again clears it.
      auth.sendProblem = null;
      await tap(tester, find.text('Send code'));
      expect(find.text(authProblemMessage(AuthProblem.offline)), findsNothing);
      expect(find.text('Enter your code'), findsOneWidget);

      auth.verifyProblem = AuthProblem.tooManyAttempts;
      await tester.enterText(field('Code'), '123456');
      await tap(tester, find.text('Sign in'));
      expect(
        find.text(authProblemMessage(AuthProblem.tooManyAttempts)),
        findsOneWidget,
      );
      expect(auth.account, isNull);
    });

    testWidgets('sends a new code, or goes back to change the address', (
      tester,
    ) async {
      await pump(tester);
      await toCode(tester);
      await tester.enterText(field('Code'), '111');
      await tap(tester, find.text('Send a new code'));
      expect(auth.sentTo, ['ana@mail.ph', 'ana@mail.ph']);
      expect(find.text('New code sent to ana@mail.ph'), findsOneWidget);
      expect(tester.widget<TextField>(field('Code')).controller!.text, '');

      await tap(tester, find.text('Use a different email'));
      expect(field('Email address'), findsOneWidget);
      expect(
        tester.widget<TextField>(field('Email address')).controller!.text,
        'ana@mail.ph',
      );
      await tester.enterText(field('Email address'), 'ben@mail.ph');
      await tap(tester, find.text('Send code'));
      expect(auth.sentTo.last, 'ben@mail.ph');
      expect(find.textContaining('We sent a code to ben@mail.ph'), findsOne);
    });

    testWidgets('one tap sends one code', (tester) async {
      await pump(tester);
      await toEmail(tester);
      final gate = auth.sendGate = Completer<void>();
      await tester.enterText(field('Email address'), 'ana@mail.ph');
      await tester.tap(find.text('Send code'));
      await tester.pump();
      // Working: the button shows progress and takes no more taps.
      expect(find.text('Send code'), findsNothing);
      final button = find.byType(FilledButton);
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      expect(tester.widget<TextField>(field('Email address')).enabled, isFalse);
      await tester.tap(button, warnIfMissed: false);
      gate.complete();
      await tester.pumpAndSettle();
      expect(auth.sentTo, ['ana@mail.ph']);
      expect(find.text('Enter your code'), findsOneWidget);
    });
  });

  group('signed in', () {
    const ana = SignedInAccount(userId: 'user-1', email: 'ana@mail.ph');

    testWidgets('shows who is signed in and signs out when confirmed', (
      tester,
    ) async {
      await pump(tester, service: FakeAuthService(account: ana));
      expect(find.text('ana@mail.ph'), findsOneWidget);
      expect(find.text(PrivacyNotice.title), findsNothing);

      await tap(tester, find.widgetWithText(OutlinedButton, 'Sign out'));
      expect(find.text('Sign out?'), findsOneWidget);
      expect(find.textContaining('Your data stays on this device'), findsOne);
      await tap(tester, find.text('Cancel'));
      expect(auth.signOuts, 0);
      expect(find.text('ana@mail.ph'), findsOneWidget);

      await tap(tester, find.widgetWithText(OutlinedButton, 'Sign out'));
      await tap(tester, find.widgetWithText(FilledButton, 'Sign out'));
      expect(auth.signOuts, 1);
      expect(find.text('Signed out'), findsOneWidget);
      // Back to the start: the notice is shown again before a new sign-in.
      expect(find.text(PrivacyNotice.title), findsOneWidget);
    });
  });

  testWidgets('a build without a backend says it has no accounts', (
    tester,
  ) async {
    await pump(tester, backend: false);
    expect(find.textContaining('has no accounts'), findsOneWidget);
    expect(find.text(PrivacyNotice.agree), findsNothing);
  });

  group('in Settings', () {
    testWidgets('without a backend there is no Account section', (
      tester,
    ) async {
      await pump(tester, location: '/settings', backend: false);
      expect(find.widgetWithText(SectionCard, 'Account'), findsNothing);
      expect(find.textContaining('Centsy has no account'), findsOneWidget);
    });

    testWidgets('signed out: offers signing in and opens Account', (
      tester,
    ) async {
      await pump(tester, location: '/settings');
      expect(find.widgetWithText(SectionCard, 'Account'), findsOneWidget);
      expect(find.text('Optional. Your data stays on this device.'), findsOne);
      expect(find.textContaining('Centsy has no account'), findsNothing);
      expect(find.textContaining('Signing in uploads none of it'), findsOne);
      await tap(tester, find.text('Sign in'));
      expect(find.widgetWithText(AppBar, 'Account'), findsOneWidget);
      expect(find.text(PrivacyNotice.title), findsOneWidget);
    });

    testWidgets('signed in: shows the address', (tester) async {
      await pump(
        tester,
        location: '/settings',
        service: FakeAuthService(
          account: const SignedInAccount(userId: 'u', email: 'ana@mail.ph'),
        ),
      );
      expect(find.text('ana@mail.ph'), findsOneWidget);
      expect(find.text('Signed in'), findsOneWidget);
    });
  });

  test('every problem has its own message', () {
    final messages = {
      for (final p in AuthProblem.values) authProblemMessage(p),
    };
    expect(messages, hasLength(AuthProblem.values.length));
  });
}
