import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickpocket/auth/session.dart';
import 'package:tickpocket/core/billing.dart';
import 'package:tickpocket/core/cards.dart';
import 'package:tickpocket/core/money.dart';
import 'package:tickpocket/core/things.dart';
import 'package:tickpocket/data/store.dart';
import 'package:tickpocket/services/reminders.dart';
import 'package:tickpocket/ui/days/check_page.dart';
import 'package:tickpocket/ui/shell.dart';
import 'package:tickpocket/ui/theme.dart';

void main() {
  // 2026-03-15 is a Sunday.
  final sunday = DateTime.utc(2026, 3, 15);
  final lastMonth = DateTime.utc(2026, 2, 10);

  setUpAll(() async {
    Things.instance = Things.parse(
      File('assets/icons/things.json').readAsStringSync(),
    );
    for (final (family, file) in [
      ('Instrument Sans', 'InstrumentSans'),
      ('Rupee', 'Rupee'),
    ]) {
      final loader = FontLoader(family);
      for (final weight in [400, 500, 600, 700]) {
        final bytes = File('assets/fonts/$file-$weight.ttf').readAsBytesSync();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await loader.load();
    }
  });

  Subscription item(
    String name,
    DateTime anchor, {
    int price = 100000,
    String? cardId,
    Ask? askChoice,
  }) => Subscription(
    id: AppStore.newId(),
    name: name,
    amountMinor: price,
    cycle: BillingCycle.monthly,
    anchor: anchor,
    color: neutralTile,
    reminders: const [2880, 0],
    cardId: cardId,
    askChoice: askChoice,
  );

  Future<(AppStore, SharedPreferences)> open(
    WidgetTester t, {
    DateTime? today,
    List<PayCard> cards = const [],
    List<Subscription> items = const [],
    List<CardCheck> checks = const [],
    Currency currency = Currency.inr,
    Size size = const Size(390, 844),
    double text = 1,
    bool still = false,
  }) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = AppStore(prefs);
    await store.open(null, null);
    await store.setCurrency(currency);
    for (final c in cards) {
      await store.saveCard(c);
    }
    if (items.isNotEmpty) await store.saveAll(items);
    for (final c in checks) {
      await store.check(c.cardId, c.day, c.amountMinor);
    }
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light, phone: true),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(text),
            disableAnimations: still,
          ),
          child: child!,
        ),
        home: AppShell(
          store: store,
          session: AppSession(store),
          reminders: Reminders(prefs),
          today: today ?? sunday,
        ),
      ),
    );
    await t.pumpAndSettle();
    return (store, prefs);
  }

  Future<void> tap(WidgetTester t, String s) async {
    await t.ensureVisible(find.text(s).last);
    await t.pumpAndSettle();
    await t.tap(find.text(s).last);
    await t.pumpAndSettle();
  }

  testWidgets('whole check from start to finish, including over screen and Why', (
    t,
  ) async {
    final blue = PayCard(id: 'blue', name: 'Blue card', addedOn: lastMonth);
    final green = PayCard(id: 'green', name: 'Green card', addedOn: lastMonth);
    final (store, _) = await open(
      t,
      cards: [blue, green],
      items: [
        // Gym on March 10 (already passed in March) + Music on March 20.
        item('Gym', DateTime.utc(2026, 3, 10), price: 300000, cardId: blue.id),
        item('Music', DateTime.utc(2026, 3, 20), price: 500000, cardId: blue.id),
        item('Rent', DateTime.utc(2026, 3, 25), price: 1000000, cardId: green.id),
      ],
    );

    expect(find.text('cards'), findsOneWidget);
    expect(find.text('to check'), findsOneWidget);
    expect(find.text('this Sunday'), findsOneWidget);
    expect(find.text('₹18,000 due in March.'), findsOneWidget);

    await tap(t, 'Start');
    expect(find.text('1 of 2'), findsOneWidget);
    expect(find.text('What’s on Blue card?'), findsOneWidget);
    expect(
      find.text(
        'You planned ₹8,000 this month. ₹3,000 of it should be on it by now.',
      ),
      findsOneWidget,
    );

    // Enter ₹3,600 -> + ₹5,000 still to come = ₹8,600 (₹600 over ₹8,000 plan).
    await tap(t, '3');
    await tap(t, '6');
    await tap(t, '0');
    await tap(t, '0');
    await tap(t, 'Next');

    expect(find.text('₹600'), findsOneWidget);
    expect(find.text('more than you planned on Blue card'), findsOneWidget);
    expect(find.text('Planned ₹8,000. It’s now ₹8,600.'), findsOneWidget);

    // Why? opens Blue card, and coming back continues to Green card.
    await tap(t, 'Why?');
    expect(find.text('Paid with this card'), findsOneWidget);
    await t.tap(find.byTooltip('Back').last);
    await t.pumpAndSettle();

    expect(find.text('2 of 2'), findsOneWidget);
    expect(find.text('What’s on Green card?'), findsOneWidget);
    await tap(t, 'As planned');

    // Green plannedSoFarMinor on March 15 is 0 (Rent is on March 25).
    expect(
      store.checks.singleWhere((c) => c.cardId == green.id).amountMinor,
      0,
    );
    expect(find.text('due in March'), findsOneWidget);
    expect(
      find.text('₹600 more than planned: ₹600 on Blue card.'),
      findsOneWidget,
    );
    await tap(t, 'Done');
    expect(find.text('to check'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('all three left buttons, quiet last time button, and entered 0', (
    t,
  ) async {
    final alpha = PayCard(id: 'a', name: 'Alpha card', addedOn: lastMonth);
    final beta = PayCard(id: 'b', name: 'Beta card', addedOn: lastMonth);
    final gamma = PayCard(id: 'g', name: 'Gamma card', addedOn: lastMonth);
    final zeta = PayCard(id: 'z', name: 'Zeta card', addedOn: lastMonth);
    final (store, _) = await open(
      t,
      cards: [alpha, beta, gamma, zeta],
      items: [
        item('Gym', DateTime.utc(2026, 3, 10), price: 200000, cardId: alpha.id),
        item('Music', DateTime.utc(2026, 3, 25), price: 100000, cardId: alpha.id),
      ],
      checks: [
        CardCheck(
          cardId: alpha.id,
          day: DateTime.utc(2026, 3, 8),
          amountMinor: 150000,
        ),
        CardCheck(
          cardId: beta.id,
          day: DateTime.utc(2026, 3, 8),
          amountMinor: 185000,
        ),
      ],
    );

    await tap(t, 'Start');
    // Alpha: has plan + earlier check -> "As planned" + quiet "Last time: ₹1,500".
    expect(find.text('As planned'), findsOneWidget);
    await tap(t, 'Last time: ₹1,500');
    await tap(t, 'Next');
    expect(
      store.checks.where((c) => c.cardId == alpha.id).last.amountMinor,
      150000,
    );

    // Beta: no plan + earlier check -> "No change".
    expect(find.text('Last time it was ₹1,850.'), findsOneWidget);
    await tap(t, 'No change');
    expect(
      store.checks.where((c) => c.cardId == beta.id).last.amountMinor,
      185000,
    );

    // Gamma: no plan + no earlier check -> "Nothing on it" saves 0.
    await tap(t, 'Nothing on it');
    expect(
      store.checks.singleWhere((c) => c.cardId == gamma.id).amountMinor,
      0,
    );

    // Zeta: Next disabled until something is typed; typing 0 enables Next and saves 0.
    final nextButton = t.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Next'),
    );
    expect(nextButton.onPressed, isNull);
    await tap(t, '0');
    await tap(t, 'Next');
    expect(
      store.checks.singleWhere((c) => c.cardId == zeta.id).amountMinor,
      0,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('keyboard only, dollars with cents, and Back / leaving halfway', (
    t,
  ) async {
    final blue = PayCard(id: 'blue', name: 'Blue card', addedOn: lastMonth);
    final green = PayCard(id: 'green', name: 'Green card', addedOn: lastMonth);
    final (store, _) = await open(
      t,
      currency: Currency.usd,
      cards: [blue, green],
    );

    await tap(t, 'Start');
    // Dollars pad shows "." instead of "000".
    expect(find.text('.'), findsOneWidget);
    expect(find.text('000'), findsNothing);

    await t.sendKeyEvent(LogicalKeyboardKey.digit1);
    await t.sendKeyEvent(LogicalKeyboardKey.digit2);
    await t.sendKeyEvent(LogicalKeyboardKey.digit3);
    await t.sendKeyEvent(LogicalKeyboardKey.digit4);
    await t.sendKeyEvent(LogicalKeyboardKey.period);
    await t.sendKeyEvent(LogicalKeyboardKey.digit5);
    await t.sendKeyEvent(LogicalKeyboardKey.digit6);
    await t.sendKeyEvent(LogicalKeyboardKey.digit7); // ignored (2 decimals max)
    await t.pumpAndSettle();
    expect(find.text('1,234.56'), findsOneWidget);

    await t.sendKeyEvent(LogicalKeyboardKey.backspace);
    await t.pumpAndSettle();
    expect(find.text('1,234.5'), findsOneWidget);

    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(store.checks.single.amountMinor, 123450);

    // Back goes to Blue card and lets it be corrected.
    expect(find.text('2 of 2'), findsOneWidget);
    await t.tap(find.byTooltip('Back').last);
    await t.pumpAndSettle();
    expect(find.text('1 of 2'), findsOneWidget);
    expect(find.text('1,234.50'), findsOneWidget);

    // Leaving halfway keeps Blue card saved, and Sunday screen shows 1 card left.
    await t.tap(find.byTooltip('Back').last);
    await t.pumpAndSettle();
    expect(find.text('card'), findsOneWidget);
    expect(find.text('to check'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('rupees accept decimal point from hardware keyboard', (t) async {
    final blue = PayCard(id: 'blue', name: 'Blue card', addedOn: lastMonth);
    final (store, _) = await open(t, currency: Currency.inr, cards: [blue]);

    await tap(t, 'Start');
    expect(find.text('000'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.digit5);
    await t.sendKeyEvent(LogicalKeyboardKey.period);
    await t.sendKeyEvent(LogicalKeyboardKey.digit5);
    await t.sendKeyEvent(LogicalKeyboardKey.digit0);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(store.checks.single.amountMinor, 550);
  });

  testWidgets('Later puts off until tomorrow, forget clears it', (t) async {
    final blue = PayCard(id: 'blue', name: 'Blue card', addedOn: lastMonth);
    final (store, prefs) = await open(t, cards: [blue]);

    await tap(t, 'Later');
    expect(find.text('to check'), findsNothing);
    expect(store.sundayQuietOn(sunday), isTrue);
    expect(store.sundayQuietOn(sunday.add(const Duration(days: 1))), isFalse);

    await prefs.setString('sunday_ask_me', '2026-03-16');
    await store.forget('me');
    expect(prefs.getString('sunday_ask_me'), isNull);
  });

  testWidgets('payment due today comes first before Sunday check', (t) async {
    final blue = PayCard(id: 'blue', name: 'Blue card', addedOn: lastMonth);
    await open(
      t,
      cards: [blue],
      items: [item('Rent', sunday, price: 1800000, askChoice: Ask.pay)],
    );
    expect(find.textContaining('Rent is due'), findsOneWidget);
    await tap(t, 'Paid');
    expect(find.text('to check'), findsOneWidget);
    expect(find.text('this Sunday'), findsOneWidget);
  });

  testWidgets('over screen does not show without plan or in first month', (
    t,
  ) async {
    final newCard = PayCard(id: 'new', name: 'New card', addedOn: sunday);
    final noPlan = PayCard(id: 'no', name: 'Free card', addedOn: lastMonth);
    await open(
      t,
      cards: [newCard, noPlan],
      items: [
        item(
          'Gym',
          sunday.add(const Duration(days: 3)),
          price: 100000,
          cardId: newCard.id,
        ),
      ],
    );
    await tap(t, 'Start');
    // Free card comes first alphabetically, no plan -> no Over screen.
    await tap(t, '5');
    await tap(t, '000');
    await tap(t, 'Next');
    // New card is in its first month -> over plan does not warn.
    expect(find.text('What’s on New card?'), findsOneWidget);
    await tap(t, '5');
    await tap(t, '000');
    await tap(t, 'Next');
    expect(find.text('more than you planned'), findsNothing);
    expect(find.text('due in March'), findsOneWidget);
  });

  for (final (size, text) in const [
    (Size(360, 600), 1.3),
    (Size(390, 844), 2.0),
    (Size(844, 390), 1.0),
    (Size(768, 1024), 1.3),
  ]) {
    testWidgets('Sunday & Check screens fit ${size.width.round()}x'
        '${size.height.round()} at ${text}x text', (t) async {
      final blue = PayCard(id: 'blue', name: 'Blue card', addedOn: lastMonth);
      final (store, _) = await open(
        t,
        size: size,
        text: text,
        cards: [blue],
        items: [
          item(
            'Rent',
            sunday.add(const Duration(days: 3)),
            price: 123456750,
            cardId: blue.id,
          ),
        ],
      );
      expect(t.takeException(), isNull);
      await tap(t, 'Start');
      expect(t.takeException(), isNull);
      expect(find.byType(CheckPage), findsOneWidget);
      await tap(t, '9');
      await tap(t, '000');
      await tap(t, 'Next');
      expect(t.takeException(), isNull);
      expect(store.checks, hasLength(1));
    });
  }
}
