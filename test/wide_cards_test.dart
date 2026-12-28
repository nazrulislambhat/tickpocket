import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickpocket/auth/session.dart';
import 'package:tickpocket/core/billing.dart';
import 'package:tickpocket/core/cards.dart';
import 'package:tickpocket/core/things.dart';
import 'package:tickpocket/data/store.dart';
import 'package:tickpocket/services/reminders.dart';
import 'package:tickpocket/ui/cards_page.dart';
import 'package:tickpocket/ui/days/check_page.dart';
import 'package:tickpocket/ui/flip_calendar.dart';
import 'package:tickpocket/ui/home_page.dart';
import 'package:tickpocket/ui/shell.dart';
import 'package:tickpocket/ui/theme.dart';
import 'package:tickpocket/ui/top_nav.dart';

void main() {
  final sunday = DateTime.utc(2026, 3, 15);
  final wednesday = DateTime.utc(2026, 3, 18);
  final addedMonday = DateTime.utc(2026, 3, 16);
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
  }) => Subscription(
    id: AppStore.newId(),
    name: name,
    amountMinor: price,
    cycle: BillingCycle.monthly,
    anchor: anchor,
    color: neutralTile,
    reminders: const [2880, 0],
    cardId: cardId,
  );

  Future<AppStore> open(
    WidgetTester t, {
    DateTime? today,
    Size size = const Size(1440, 900),
    List<PayCard> cards = const [],
    List<Subscription> items = const [],
    List<CardCheck> checks = const [],
  }) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = AppStore(prefs);
    await store.open(null, null);
    for (final c in cards) {
      await store.saveCard(c);
    }
    if (items.isNotEmpty) await store.saveAll(items);
    for (final c in checks) {
      await store.check(c.cardId, c.day, c.amountMinor);
    }
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: AppShell(
          store: store,
          session: AppSession(store),
          reminders: Reminders(prefs),
          today: today ?? sunday,
          offerSeveral: false,
        ),
      ),
    );
    await t.pumpAndSettle();
    return store;
  }

  Future<void> tap(WidgetTester t, String s) async {
    await t.ensureVisible(find.text(s).last);
    await t.pumpAndSettle();
    await t.tap(find.text(s).last);
    await t.pumpAndSettle();
  }

  testWidgets('Cards tab hidden without cards, Add a card available in + menu', (
    t,
  ) async {
    final store = await open(t, today: wednesday);
    expect(find.text('Cards'), findsNothing);
    expect(find.text('Overview'), findsOneWidget);
    expect(find.byType(FlipCalendar), findsNothing);

    await t.tap(find.byTooltip('Add menu'));
    await t.pumpAndSettle();
    await tap(t, 'Add a card');
    await t.enterText(find.byType(TextField).first, 'Blue card');
    await t.pumpAndSettle();
    await tap(t, 'Save');

    expect(store.cards.single.name, 'Blue card');
    expect(
      find.descendant(of: find.byType(TopNav), matching: find.text('Cards')),
      findsOneWidget,
    );
    expect(find.byType(CardsPage), findsOneWidget);

    // Adding an expense on the card shows up immediately this month.
    await tap(t, 'Add an expense');
    await t.enterText(find.byType(TextField).first, 'Coffee');
    await t.enterText(find.byType(TextField).last, '450');
    await t.pumpAndSettle();
    await tap(t, 'Save');
    expect(store.month(wednesday).of(store.cards.single.id)!.plannedMinor, 45000);
    expect(find.text('Coffee'), findsWidgets);
    expect(find.textContaining('450'), findsWidgets);
    expect(t.takeException(), isNull);
  });

  for (final size in const [
    Size(1024, 768),
    Size(1440, 900),
    Size(1920, 1080),
  ]) {
    testWidgets('strip, Dashboard/List toggle, keyboard check, and Cards tab at '
        '${size.width.round()}x${size.height.round()}', (t) async {
      final blue = PayCard(id: 'blue', name: 'Blue card', addedOn: lastMonth);
      final green = PayCard(id: 'green', name: 'Green card', addedOn: lastMonth);
      final store = await open(
        t,
        size: size,
        today: sunday,
        cards: [blue, green],
        items: [
          item('Gym', DateTime.utc(2026, 3, 10), price: 300000, cardId: blue.id),
          item('Rent', DateTime.utc(2026, 3, 24), price: 1800000),
        ],
        checks: [CardCheck(cardId: blue.id, day: DateTime.utc(2026, 3, 8), amountMinor: 250000)],
      );

      // Editorial dashboard appears (no FlipCalendar), with Dashboard & List toggle.
      expect(find.byType(FlipCalendar), findsNothing);
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('List'), findsOneWidget);
      expect(find.text('2 cards to check this week'), findsOneWidget);

      await tap(t, 'List');
      expect(store.homeView, HomeView.list);
      expect(find.text('Payments in March'), findsOneWidget);
      await tap(t, 'Dashboard');
      expect(store.homeView, HomeView.dashboard);

      await tap(t, 'Start');
      expect(find.byType(CheckPage), findsOneWidget);
      expect(find.text('What’s on Blue card?'), findsOneWidget);

      // Keyboard only on computer check panel.
      await t.sendKeyEvent(LogicalKeyboardKey.digit2);
      await t.sendKeyEvent(LogicalKeyboardKey.digit5);
      await t.sendKeyEvent(LogicalKeyboardKey.digit0);
      await t.sendKeyEvent(LogicalKeyboardKey.digit0);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();

      expect(find.text('What’s on Green card?'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.digit0);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();

      expect(find.text('due in March'), findsOneWidget);
      await tap(t, 'See all');
      expect(find.byType(CardsPage), findsOneWidget);
      expect(find.text('Everything else'), findsOneWidget);
      expect(find.text('Your totals'), findsOneWidget);

      // Switch selected card and verify right pane updates.
      await tap(t, 'Green card');
      expect(find.text('No expenses on this card yet.'), findsOneWidget);
      expect(store.checks.where((c) => c.day == sunday), hasLength(2));
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('changing window size between wide and narrow mid-check loses nothing', (
    t,
  ) async {
    final blue = PayCard(id: 'blue', name: 'Blue card', addedOn: lastMonth);
    final green = PayCard(id: 'green', name: 'Green card', addedOn: lastMonth);
    final store = await open(
      t,
      size: const Size(1440, 900),
      today: sunday,
      cards: [blue, green],
    );

    await tap(t, 'Start');
    await t.sendKeyEvent(LogicalKeyboardKey.digit1);
    await t.sendKeyEvent(LogicalKeyboardKey.digit5);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(find.text('2 of 2'), findsOneWidget);

    await t.sendKeyEvent(LogicalKeyboardKey.digit4);
    await t.sendKeyEvent(LogicalKeyboardKey.digit2);
    await t.pumpAndSettle();
    expect(find.text('42'), findsOneWidget);

    // Resize to narrow phone mid-check.
    t.view.physicalSize = const Size(390, 844);
    await t.pumpAndSettle();
    expect(find.text('2 of 2'), findsOneWidget);
    expect(find.text('42'), findsOneWidget);
    expect(t.takeException(), isNull);

    // Resize back to wide desktop and finish with Enter.
    t.view.physicalSize = const Size(1440, 900);
    await t.pumpAndSettle();
    expect(find.text('42'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();

    expect(store.checks.singleWhere((c) => c.cardId == blue.id).amountMinor, 1500);
    expect(store.checks.singleWhere((c) => c.cardId == green.id).amountMinor, 4200);
    expect(t.takeException(), isNull);
  });

  testWidgets('Later on wide strip puts off for today', (t) async {
    final blue = PayCard(id: 'blue', name: 'Blue card', addedOn: lastMonth);
    final store = await open(t, today: sunday, cards: [blue]);
    expect(find.text('1 card to check this week'), findsOneWidget);
    await tap(t, 'Later');
    expect(find.text('1 card to check this week'), findsNothing);
    expect(store.sundayQuietOn(sunday), isTrue);
  });

  testWidgets('CardsPage edit and delete with undo on wide window', (t) async {
    final blue = PayCard(id: 'blue', name: 'Blue card', addedOn: addedMonday);
    final store = await open(
      t,
      today: wednesday,
      cards: [blue],
      items: [item('Gym', DateTime.utc(2026, 3, 20), price: 149900, cardId: blue.id)],
    );
    await tap(t, 'Cards');
    await tap(t, 'Edit');
    await t.enterText(find.byType(TextField).first, 'Navy card');
    await tap(t, 'Save');
    expect(store.findCard(blue.id)!.name, 'Navy card');

    await tap(t, 'Delete');
    await tap(t, 'Delete');
    expect(store.cards, isEmpty);
    await tap(t, 'Undo');
    expect(store.cards.single.name, 'Navy card');
    expect(t.takeException(), isNull);
  });

  testWidgets('changing an existing card expense date updates anchor', (t) async {
    final blue = PayCard(id: 'blue', name: 'Blue card', addedOn: addedMonday);
    final store = await open(
      t,
      today: wednesday,
      cards: [blue],
      items: [item('Gym', DateTime.utc(2026, 3, 20), price: 149900, cardId: blue.id)],
    );
    await tap(t, 'Cards');
    await tap(t, 'Gym');
    expect(find.text('Friday 20 March 2026'), findsOneWidget);
    await tap(t, 'Friday 20 March 2026');
    await tap(t, '10');
    await tap(t, 'OK');
    await tap(t, 'Save');
    expect(
      store.find(store.items.single.id)!.anchor,
      DateTime.utc(2026, 3, 10),
    );
    expect(t.takeException(), isNull);
  });
}
