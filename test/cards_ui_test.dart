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
import 'package:tickpocket/ui/days/card_page.dart';
import 'package:tickpocket/ui/days/form_page.dart';
import 'package:tickpocket/ui/editor_page.dart';
import 'package:tickpocket/ui/shell.dart';
import 'package:tickpocket/ui/theme.dart';

void main() {
  // Wednesday, with existing cards added Monday so the Sunday check isn't open.
  final today = DateTime.utc(2026, 3, 18);
  final addedThisWeek = DateTime.utc(2026, 3, 16);
  DateTime day(int n) => today.add(Duration(days: n));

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
    int inDays, {
    int price = 149900,
    BillingCycle cycle = BillingCycle.monthly,
    String? cardId,
    Decision decision = Decision.none,
  }) => Subscription(
    id: AppStore.newId(),
    name: name,
    amountMinor: price,
    cycle: cycle,
    anchor: day(inDays),
    color: neutralTile,
    reminders: const [2880, 0],
    cardId: cardId,
    decision: decision,
    decidedOn: decision == Decision.none ? null : day(inDays),
  );

  Future<(AppStore, Reminders)> open(
    WidgetTester t, {
    List<Subscription> items = const [],
    List<PayCard> cards = const [],
    Size size = const Size(390, 844),
    double text = 1,
    bool dark = false,
    Widget? home,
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
    final reminders = Reminders(prefs);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(
          dark ? Brightness.dark : Brightness.light,
          phone: size.width < 900 || size.height < 480,
        ),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)),
          child: child!,
        ),
        home:
            home ??
            AppShell(
              store: store,
              session: AppSession(store),
              reminders: reminders,
              today: today,
            ),
      ),
    );
    await t.pumpAndSettle();
    return (store, reminders);
  }

  Future<void> tap(WidgetTester t, String s) async {
    if (find.text(s).evaluate().isEmpty) {
      await t.scrollUntilVisible(
        find.text(s),
        150,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .last,
      );
    }
    await t.ensureVisible(find.text(s).last);
    await t.pumpAndSettle();
    await t.tap(find.text(s).last);
    await t.pumpAndSettle();
  }

  testWidgets('card question is hidden without cards, Add a card shows in Pick', (
    t,
  ) async {
    await open(t);
    await tap(t, 'Add what I pay for');
    expect(find.text('Add a card'), findsOneWidget);
    await tap(t, 'Rent');
    await tap(t, 'Add 1 price');
    expect(find.text('What do you pay with?'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('adding a card with items, moving from another card, editing', (
    t,
  ) async {
    final green = PayCard(
      id: AppStore.newId(),
      name: 'Green card',
      addedOn: addedThisWeek,
    );
    final (store, reminders) = await open(
      t,
      cards: [green],
      items: [
        item('Gym', 3, price: 149900, cardId: green.id),
        item('Music', 5, price: 11900),
        item('Rent', 7, price: 1800000),
      ],
    );
    await tap(t, 'See all 3');
    await t.tap(find.byTooltip('Add a payment'));
    await t.pumpAndSettle();
    await tap(t, 'Add a card');

    await t.enterText(find.byType(TextField).first, 'Blue card');
    await t.pumpAndSettle();
    expect(find.textContaining('On Green card'), findsOneWidget);

    await tap(t, 'Music');
    // Moving Gym from Green card asks first.
    await tap(t, 'Gym');
    expect(find.text('Move Gym?'), findsOneWidget);
    await tap(t, 'Cancel');
    expect(store.items.firstWhere((s) => s.name == 'Gym').cardId, green.id);

    await tap(t, 'Gym');
    await tap(t, 'Move');
    await tap(t, 'Save');

    final blue = store.cards.firstWhere((c) => c.name == 'Blue card');
    expect(blue.addedOn, today);
    expect(reminders.style.sundayMinute, 660);
    expect(store.month(today).of(blue.id)!.plannedMinor, 149900 + 11900);
    expect(store.month(today).of(green.id)!.plannedMinor, 0);

    // Keep an existing total intact when editing the card.
    await store.check(blue.id, today, 50000);
    await tap(t, 'Edit card');
    expect(find.text('2 expenses, ₹1,618'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Navy card');
    await tap(t, 'Save');

    final updated = store.findCard(blue.id)!;
    expect(updated.name, 'Navy card');
    expect(updated.addedOn, today);
    expect(store.checks.single.amountMinor, 50000);
    expect(t.takeException(), isNull);
  });

  for (final withItems in [false, true]) {
    testWidgets('deleting a card (${withItems ? 'with' : 'keeping'} items) and undo', (
      t,
    ) async {
      final blue = PayCard(
        id: AppStore.newId(),
        name: 'Blue card',
        addedOn: addedThisWeek,
      );
      final (store, _) = await open(
        t,
        cards: [blue],
        items: [
          item('Gym', 3, cardId: blue.id),
          item('Music', 5, cardId: blue.id),
          item('Rent', 7),
        ],
      );
      await store.check(blue.id, today, 90000);
      await tap(t, 'See all 3');
      await t.tap(find.textContaining('due in March').last);
      await t.pumpAndSettle();
      await tap(t, 'Blue card');
      await tap(t, 'Edit card');
      await tap(t, 'Delete this card');

      expect(find.text('Delete Blue card?'), findsOneWidget);
      if (withItems) await tap(t, 'Delete them too');
      await tap(t, 'Delete');

      expect(store.cards, isEmpty);
      expect(store.checks, isEmpty);
      expect(store.items.length, withItems ? 1 : 3);
      expect(find.text('Undo'), findsOneWidget);

      await tap(t, 'Undo');
      expect(store.cards.single.name, 'Blue card');
      expect(store.checks.single.amountMinor, 90000);
      expect(store.items.where((s) => s.cardId == blue.id).length, 2);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('changing and adding expenses on a card, and undo', (t) async {
    final blue = PayCard(id: AppStore.newId(), name: 'Blue card', addedOn: day(-5));
    final green = PayCard(id: AppStore.newId(), name: 'Green card', addedOn: day(-5));
    final gym = item(
      'Gym',
      4,
      price: 150000,
      cardId: blue.id,
      decision: Decision.keep,
    );
    final music = item('Music', 6, price: 11900, cardId: green.id);
    final (store, reminders) = await open(t, cards: [blue, green], items: [gym, music]);

    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light, phone: true),
        home: CardPage(
          store: store,
          reminders: reminders,
          today: today,
          id: blue.id,
        ),
      ),
    );
    await t.pumpAndSettle();

    // Change price preserves date, reminders, and decision.
    await tap(t, 'Gym');
    expect(find.text('Paid with Blue card'), findsOneWidget);
    await t.enterText(find.byType(TextField), '2000');
    await tap(t, 'Save');
    final savedGym = store.find(gym.id)!;
    expect(savedGym.amountMinor, 200000);
    expect(savedGym.anchor, gym.anchor);
    expect(savedGym.reminders, gym.reminders);
    expect(savedGym.decision, Decision.keep);

    // Take off card and undo.
    await tap(t, 'Gym');
    await tap(t, 'Take it off this card');
    expect(store.find(gym.id)!.cardId, isNull);
    await tap(t, 'Undo');
    expect(store.find(gym.id)!.cardId, blue.id);

    // Delete item and undo.
    await tap(t, 'Gym');
    await tap(t, 'Delete Gym');
    expect(store.find(gym.id), isNull);
    await tap(t, 'Undo');
    expect(store.find(gym.id)!.cardId, blue.id);

    // Add an existing item from another card, plus a new expense.
    await tap(t, 'Add an expense');
    expect(find.textContaining('On Green card'), findsOneWidget);
    await tap(t, 'Add');
    expect(find.text('Move Music?'), findsOneWidget);
    await tap(t, 'Move');
    expect(store.find(music.id)!.cardId, blue.id);

    await tap(t, 'Add an expense');
    await t.enterText(find.byType(TextField).first, 'Internet');
    await t.enterText(find.byType(TextField).last, '999');
    await tap(t, 'Save');
    final added = store.items.singleWhere((s) => s.name == 'Internet');
    expect(added.cardId, blue.id);
    expect(added.anchor, today);
    expect(store.month(today).of(blue.id)!.items.any((s) => s.id == added.id), isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('editor on a wide window sets and keeps cardId', (t) async {
    final blue = PayCard(id: AppStore.newId(), name: 'Blue card', addedOn: day(-5));
    final green = PayCard(id: AppStore.newId(), name: 'Green card', addedOn: day(-5));
    final existing = item('Gym', 4, cardId: blue.id);
    SharedPreferences.setMockInitialValues({});
    final store = AppStore(await SharedPreferences.getInstance());
    await store.open(null, null);
    await store.saveCard(blue);
    await store.saveCard(green);
    await store.save(existing);

    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1280, 800);
    addTearDown(t.view.reset);

    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light, phone: false),
        home: EditorPage(
          store: store,
          reminders: Reminders(),
          today: today,
          existing: existing,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('What do you pay with?'), findsOneWidget);
    await tap(t, 'Green card');
    await tap(t, 'Save');
    expect(store.find(existing.id)!.cardId, green.id);
    expect(t.takeException(), isNull);
  });

  testWidgets('FormPage shows "What do you pay with?" and "more" with many cards', (
    t,
  ) async {
    final cards = [
      for (final n in ['Amber', 'Blue', 'Coral', 'Green', 'Plum'])
        PayCard(id: AppStore.newId(), name: '$n card', addedOn: day(-1)),
    ];
    SharedPreferences.setMockInitialValues({});
    final store = AppStore(await SharedPreferences.getInstance());
    await store.open(null, null);
    for (final c in cards) {
      await store.saveCard(c);
    }
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);

    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light, phone: true),
        home: FormPage(
          store: store,
          reminders: Reminders(),
          today: today,
          name: 'Gym',
        ),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, '2 more');
    await tap(t, 'Plum card');
    await t.enterText(find.byType(TextField), '1499');
    await tap(t, 'Save');
    expect(store.items.single.cardId, cards.last.id);
    expect(t.takeException(), isNull);
  });

  for (final (size, text) in const [
    (Size(360, 600), 1.3),
    (Size(390, 844), 2.0),
    (Size(844, 390), 1.0),
    (Size(768, 1024), 1.3),
  ]) {
    testWidgets('cards screens fit ${size.width.round()}x${size.height.round()} '
        'at ${text}x text', (t) async {
      final blue = PayCard(
        id: AppStore.newId(),
        name: 'Blue card',
        addedOn: addedThisWeek,
      );
      final (store, _) = await open(
        t,
        size: size,
        text: text,
        cards: [blue],
        items: [
          item('A subscription with quite a long name', 3, price: 123456750, cardId: blue.id),
          item('Gym', 5, price: 149900),
        ],
      );
      await tap(t, 'See all 2');
      await t.tap(find.textContaining('due in March').last);
      await t.pumpAndSettle();
      await tap(t, 'Blue card');
      expect(t.takeException(), isNull);
      await tap(t, 'Add an expense');
      expect(t.takeException(), isNull);
      await t.tap(find.byTooltip('Back').last);
      await t.pumpAndSettle();
      await tap(t, 'Edit card');
      expect(t.takeException(), isNull);
      await tap(t, 'Delete this card');
      expect(t.takeException(), isNull);
      expect(store.cards, hasLength(1));
    });
  }
}
