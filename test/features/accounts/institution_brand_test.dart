import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/account_style.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/institution_brands.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

/// Redesign N2: the institution registry, card colours and the account
/// form's institution field and colour choice.
void main() {
  group('registry', () {
    test('matches by name or alias, ignoring case, spaces, punctuation', () {
      expect(InstitutionBrands.match('BPI')?.id, 'bpi');
      expect(
        InstitutionBrands.match('bank of the philippine islands')?.id,
        'bpi',
      );
      expect(InstitutionBrands.match('Land Bank')?.id, 'landbank');
      expect(InstitutionBrands.match(' land-bank ')?.id, 'landbank');
      expect(InstitutionBrands.match('PayMaya')?.id, 'maya');
      expect(InstitutionBrands.match('My Credit Union'), isNull);
      expect(InstitutionBrands.match(''), isNull);
      expect(InstitutionBrands.match('  '), isNull);
      expect(InstitutionBrands.match(null), isNull);
    });

    test('ids are unique and no name or alias names two brands', () {
      final all = InstitutionBrands.all;
      expect({for (final b in all) b.id}, hasLength(all.length));
      String key(String s) =>
          s.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');
      final keys = [
        for (final b in all)
          for (final n in {key(b.name), ...b.aliases.map(key)}) n,
      ];
      expect(keys.toSet(), hasLength(keys.length));
      for (final b in all) {
        expect(b.monogram.length, inInclusiveRange(1, 4), reason: b.id);
        expect(b.logoAsset, isNull, reason: 'no official logos bundled');
      }
    });

    test('search lists the ones that fit the type first, then by name', () {
      final wallet = InstitutionBrands.search('', kind: AccountKind.ewallet);
      expect(wallet, hasLength(InstitutionBrands.all.length));
      final firstBank = wallet.indexWhere(
        (b) => b.type == InstitutionType.bank,
      );
      expect(
        wallet.skip(firstBank).every((b) => b.type == InstitutionType.bank),
        isTrue,
      );
      expect(
        InstitutionBrands.search(
          'g',
          kind: AccountKind.ewallet,
        ).take(2).map((b) => b.name),
        ['GCash', 'GrabPay'],
      );
      expect(
        InstitutionBrands.search('g', kind: AccountKind.bank).first.name,
        'GoTyme Bank',
      );
      expect(
        InstitutionBrands.search('philippine islands').single.name,
        'BPI',
        reason: 'aliases are searched',
      );
      expect(InstitutionBrands.search('zzz'), isEmpty);
    });

    test('monograms for any name', () {
      expect(monogramFor('BPI'), 'BPI');
      expect(monogramFor('gcash'), 'G');
      expect(monogramFor('Tonik Digital Bank'), 'TD');
      expect(monogramFor('cooperative'), 'C');
      expect(monogramFor('(my) piggy'), 'MP');
      expect(monogramFor('  '), '');
    });
  });

  group('card colours', () {
    test('ink reaches 4.5:1 on every swatch and institution colour', () {
      final fills = {
        for (final s in CardPalette.swatches) s.name: s.color,
        for (final b in InstitutionBrands.all) b.name: b.color,
      };
      for (final MapEntry(:key, :value) in fills.entries) {
        expect(
          contrastRatio(CardInk.on(value), value),
          greaterThanOrEqualTo(WcagAA.text),
          reason: key,
        );
      }
    });

    test('ink reaches 4.5:1 on every type colour', () {
      for (final k in AccountKind.values) {
        final fill = accountKindCardColor(k);
        expect(
          contrastRatio(CardInk.on(fill), fill),
          greaterThanOrEqualTo(WcagAA.text),
          reason: k.name,
        );
      }
    });

    test('swatches are distinct and found by their stored value', () {
      final argbs = [for (final s in CardPalette.swatches) s.color.toARGB32()];
      expect(argbs.toSet(), hasLength(argbs.length));
      expect(CardPalette.byArgb(argbs[3])?.name, 'Teal');
      expect(CardPalette.byArgb(0xFF123456), isNull);
      expect(CardPalette.byArgb(null), isNull);
    });

    test(
      'a card is the chosen colour, else the institution, else the type',
      () {
        expect(
          accountCardColor(
            kind: AccountKind.bank,
            institution: 'BPI',
            chosen: 0xFF0E7C7B,
          ),
          const Color(0xFF0E7C7B),
        );
        expect(
          accountCardColor(kind: AccountKind.bank, institution: 'bpi'),
          InstitutionBrands.match('BPI')!.color,
        );
        expect(
          accountCardColor(kind: AccountKind.bank, institution: 'My Co-op'),
          accountKindCardColor(AccountKind.bank),
        );
      },
    );
  });

  group('account form', () {
    final institution = find.widgetWithText(
      TextField,
      'Bank or provider (optional)',
    );

    Future<SeededApp> pumpAt(WidgetTester tester, String location) async {
      tester.view
        ..physicalSize = const Size(390, 1400)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = await SeededApp.create();
      addTearDown(app.db.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: appOverrides(app.db, location: app.location(location)),
          child: const CentsyApp(),
        ),
      );
      await tester.pumpAndSettle();
      return app;
    }

    Future<void> tap(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    Future<void> edit(WidgetTester tester) async {
      await tap(tester, find.byIcon(Symbols.more_vert_rounded));
      await tap(tester, find.text('Edit').last);
    }

    Future<AccountRow> row(SeededApp app, String name) => (app.db.select(
      app.db.accountTable,
    )..where((a) => a.name.equals(name))).getSingle();

    Finder monogramIn(Finder f) =>
        find.descendant(of: f, matching: find.byType(BrandMonogram));

    // material_ui's Tooltip, which find.byTooltip does not know.
    Finder swatch(String name) =>
        find.byWidgetPredicate((w) => w is Tooltip && w.message == name);

    // The swatch's own node, under the tooltip's.
    Finder swatchNode(String name) => find.descendant(
      of: swatch(name),
      matching: find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == name,
      ),
    );

    Finder optionTile(String name) => find.byWidgetPredicate(
      (w) =>
          w is ListTile && w.title is Text && (w.title! as Text).data == name,
    );

    testWidgets('pick a suggested bank and a colour; both are saved', (
      tester,
    ) async {
      final app = await pumpAt(tester, '/accounts');
      await tap(tester, find.widgetWithText(OutlinedButton, 'Add account'));
      await tap(tester, find.widgetWithText(CategoryTile, 'Bank'));
      await tester.enterText(find.byType(TextField).first, 'Payroll');

      expect(monogramIn(institution), findsNothing);
      await tester.enterText(institution, 'bp');
      await tester.pumpAndSettle();
      final option = optionTile('BPI');
      expect(option, findsOneWidget);
      expect(monogramIn(option), findsOneWidget);
      await tap(tester, option);
      expect(optionTile('BPI'), findsNothing);
      expect(monogramIn(institution), findsOneWidget);
      expect(find.text("Automatic: BPI's colour."), findsOneWidget);

      await tap(tester, swatch('Teal'));
      expect(find.text('Teal'), findsOneWidget);
      await tap(tester, find.widgetWithText(FilledButton, 'Add account'));

      final saved = await row(app, 'Payroll');
      expect(saved.institution, 'BPI');
      expect(saved.color, 0xFF0E7C7B);
    });

    testWidgets('a name Centsy does not know is kept as typed, automatic', (
      tester,
    ) async {
      final app = await pumpAt(tester, '/accounts');
      await tap(tester, find.widgetWithText(OutlinedButton, 'Add account'));
      await tap(tester, find.widgetWithText(CategoryTile, 'Savings'));
      await tester.enterText(find.byType(TextField).first, 'Co-op');
      await tester.enterText(institution, 'Teachers Co-op');
      await tester.pumpAndSettle();
      expect(find.text('Automatic: the Savings colour.'), findsOneWidget);
      await tap(tester, find.widgetWithText(FilledButton, 'Add account'));
      final saved = await row(app, 'Co-op');
      expect(saved.institution, 'Teachers Co-op');
      expect(saved.color, isNull);
    });

    testWidgets('keyboard: arrow keys move through suggestions, Enter picks', (
      tester,
    ) async {
      await pumpAt(tester, '/accounts');
      await tap(tester, find.widgetWithText(OutlinedButton, 'Add account'));
      await tap(tester, find.widgetWithText(CategoryTile, 'E-wallet'));
      await tester.enterText(institution, 'g');
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(institution).controller!.text, 'GrabPay');
    });

    testWidgets('edit: keeps the colour, changes it, back to automatic', (
      tester,
    ) async {
      final app = await pumpAt(tester, '/accounts/{maya}');
      await edit(tester);
      expect(find.text("Automatic: Maya's colour."), findsOneWidget);
      await tap(tester, swatch('Purple'));
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect((await row(app, 'Maya')).color, 0xFF5B3C9E);

      // The toast covers the Save bar until it goes (Known issues).
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await edit(tester);
      expect(find.text('Purple'), findsOneWidget);
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect((await row(app, 'Maya')).color, 0xFF5B3C9E, reason: 'kept');

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await edit(tester);
      await tap(tester, swatch('Automatic'));
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect((await row(app, 'Maya')).color, isNull);
    });

    testWidgets('a colour from another device stays until changed', (
      tester,
    ) async {
      final app = await pumpAt(tester, '/accounts/{maya}');
      await (app.db.update(app.db.accountTable)
            ..where((a) => a.name.equals('Maya')))
          .write(const AccountTableCompanion(color: Value(0xFF123456)));
      await tester.pumpAndSettle();
      await edit(tester);
      expect(swatch('Current colour'), findsOneWidget);
      expect(find.text('A colour set on another device.'), findsOneWidget);
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect((await row(app, 'Maya')).color, 0xFF123456);
    });

    testWidgets('swatches: 48 px targets, named, one chosen at a time', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpAt(tester, '/accounts');
      await tap(tester, find.widgetWithText(OutlinedButton, 'Add account'));
      expect(
        tester.getSemantics(swatchNode('Automatic')),
        isSemantics(
          label: 'Automatic',
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
        ),
      );
      for (final s in CardPalette.swatches) {
        final size = tester.getSize(swatch(s.name));
        expect(size.width, greaterThanOrEqualTo(TouchTarget.min));
        expect(size.height, greaterThanOrEqualTo(TouchTarget.min));
      }
      await tap(tester, swatch('Green'));
      expect(
        tester.getSemantics(swatchNode('Green')),
        isSemantics(
          label: 'Green',
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getSemantics(swatchNode('Automatic')),
        isSemantics(
          label: 'Automatic',
          isButton: true,
          hasSelectedState: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('the card on Accounts takes the chosen colour', (tester) async {
      final app = await pumpAt(tester, '/accounts');
      final maya = find.widgetWithText(WalletCard, 'Maya');
      expect(
        tester.widget<WalletCard>(maya).color,
        InstitutionBrands.match('Maya')!.color,
      );
      await (app.db.update(app.db.accountTable)
            ..where((a) => a.name.equals('Maya')))
          .write(const AccountTableCompanion(color: Value(0xFF5B3C9E)));
      await tester.pumpAndSettle();
      expect(tester.widget<WalletCard>(maya).color, const Color(0xFF5B3C9E));
    });
  });

  group('wallet card', () {
    Future<void> pumpCard(
      WidgetTester tester,
      Color color, {
      Brightness brightness = Brightness.light,
      int? used,
    }) => tester.pumpWidget(
      MaterialApp(
        theme: buildCentsyTheme(brightness),
        home: Scaffold(
          body: SizedBox(
            width: 200,
            child: WalletCard(
              icon: Symbols.credit_card_rounded,
              monogram: 'BDO',
              name: 'Card',
              balance: Money(874000, Currencies.php),
              caption: 'Owed · Credit card',
              color: color,
              creditUsedPercent: used,
            ),
          ),
        ),
      ),
    );

    Color inkOf(WidgetTester tester, String text) =>
        tester.widget<Text>(find.text(text)).style!.color!;

    testWidgets('text is in the ink for its fill, in both themes', (
      tester,
    ) async {
      for (final brightness in Brightness.values) {
        await pumpCard(tester, const Color(0xFF9FE870), brightness: brightness);
        expect(inkOf(tester, 'Card'), CardInk.dark);
        expect(inkOf(tester, 'Owed · Credit card'), CardInk.dark);
        await pumpCard(tester, const Color(0xFF1F2A30), brightness: brightness);
        expect(inkOf(tester, 'Card'), CardInk.light);
        expect(inkOf(tester, '₱8,740.00'), CardInk.light);
      }
    });

    testWidgets('near or over the limit is marked in the ink', (tester) async {
      const fill = Color(0xFF0B3C8C);
      await pumpCard(tester, fill, used: 30);
      expect(find.byIcon(Symbols.warning_rounded), findsNothing);
      expect(find.byIcon(Symbols.error_rounded), findsNothing);
      await pumpCard(tester, fill, used: 85);
      expect(find.byIcon(Symbols.warning_rounded), findsOneWidget);
      await pumpCard(tester, fill, used: 120);
      expect(find.byIcon(Symbols.error_rounded), findsOneWidget);
      expect(
        tester.widget<Icon>(find.byIcon(Symbols.error_rounded)).color,
        CardInk.light,
      );
    });
  });
}
