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
import 'package:tickpocket/ui/days/month_page.dart';
import 'package:tickpocket/ui/shell.dart';
import 'package:tickpocket/ui/theme.dart';

void main() {
  // Wednesday so Sunday check doesn't intercept AppShell.
  final today = DateTime.utc(2026, 3, 18);
  final addedThisWeek = DateTime.utc(2026, 3, 16);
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
    BillingCycle cycle = BillingCycle.monthly,
    String? cardId,
  }) => Subscription(
    id: AppStore.newId(),
    name: name,
    amountMinor: price,
    cycle: cycle,
    anchor: anchor,
    color: neutralTile,
    reminders: const [2880, 0],
    cardId: cardId,
  );

  Future<AppStore> open(
    WidgetTester t, {
    List<PayCard> cards = const [],
    List<Subscription> items = const [],
    List<CardCheck> checks = const [],
    DateTime? now,
    Size size = const Size(390, 844),
    double text = 1,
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
    for (final c in checks) {
      await store.check(c.cardId, c.day, c.amountMinor);
    }
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light, phone: true),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)),
          child: child!,
        ),
        home:
            home ??
            AppShell(
              store: store,
              session: AppSession(store),
              reminders: Reminders(prefs),
              today: now ?? today,
            ),
      ),
    );
    await t.pumpAndSettle();
    return store;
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

  testWidgets('list page is unchanged without cards', (t) async {
    await open(
      t,
      items: [item('Rent', DateTime.utc(2026, 3, 24), price: 1800000)],
    );
    await tap(t, 'See all 1');
    expect(find.textContaining('in the next 30 days'), findsOneWidget);
    expect(find.textContaining('due in March'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('totals match between list page and month page, nothing doubled', (
    t,
  ) async {
    final blue = PayCard(id: 'blue', name: 'Blue card', addedOn: addedThisWeek);
    final green = PayCard(id: 'green', name: 'Green card', addedOn: addedThisWeek);
    final coral = PayCard(id: 'coral', name: 'Coral card', addedOn: addedThisWeek);
    final plum = PayCard(id: 'plum', name: 'Plum card', addedOn: addedThisWeek);
    final amber = PayCard(id: 'amber', name: 'Amber card', addedOn: addedThisWeek);

    final store = await open(
      t,
      cards: [blue, green, coral, plum, amber],
      items: [
        // Blue: planned 3,000, check 3,600 -> 600 over plan.
        item('Gym', DateTime.utc(2026, 3, 10), price: 300000, cardId: blue.id),
        // Green: planned 2,000, check 2,000 -> As planned.
        item('Music', DateTime.utc(2026, 3, 10), price: 200000, cardId: green.id),
        // Coral: planned 2,000, check 1,800 -> 200 under plan.
        item('Phone', DateTime.utc(2026, 3, 10), price: 200000, cardId: coral.id),
        // Yearly loose item not due in March -> left out of Everything else.
        item(
          'Domain',
          DateTime.utc(2026, 7, 10),
          price: 99900,
          cycle: BillingCycle.yearly,
        ),
        // Weekly loose item: 4 occurrences in March (6, 13, 20, 27) * 500 = 2,000.
        item(
          'Milk',
          DateTime.utc(2026, 3, 6),
          price: 50000,
          cycle: BillingCycle.weekly,
        ),
        item('Rent', DateTime.utc(2026, 3, 24), price: 1000000),
      ],
      checks: [
        CardCheck(cardId: blue.id, day: today, amountMinor: 360000),
        CardCheck(cardId: green.id, day: today, amountMinor: 200000),
        CardCheck(cardId: coral.id, day: today, amountMinor: 180000),
        // Plum: no plan, check 500 -> No plan.
        CardCheck(cardId: plum.id, day: today, amountMinor: 50000),
        // Amber: no plan, check 0 -> Nothing on it.
        CardCheck(cardId: amber.id, day: today, amountMinor: 0),
      ],
    );

    // Cards = 3,600 + 2,000 + 1,800 + 500 + 0 = 7,900.
    // Loose = 2,000 (Milk) + 10,000 (Rent) = 12,000. Total = 19,900.
    expect(store.month(today).dueMinor, 1990000);
    await tap(t, 'See all 6');
    expect(find.textContaining('₹19,900 due in March'), findsOneWidget);

    await t.tap(find.textContaining('due in March').last);
    await t.pumpAndSettle();

    expect(find.byType(MonthPage), findsOneWidget);
    expect(find.text('₹19,900'), findsOneWidget);
    expect(find.text('₹7,900'), findsOneWidget);
    expect(find.text('₹12,000'), findsOneWidget);
    expect(
      find.text('₹900 more than planned. Cards checked today.'),
      findsOneWidget,
    );
    expect(find.text('₹600 over plan'), findsOneWidget);
    expect(find.text('As planned'), findsOneWidget);
    expect(find.text('₹200 under plan'), findsOneWidget);
    expect(find.text('No plan'), findsOneWidget);
    expect(find.text('Nothing on it'), findsOneWidget);

    // Milk is grouped into one row with 4 payments = ₹2,000; Domain is left out.
    expect(find.text('Milk'), findsOneWidget);
    expect(find.text('4 payments'), findsOneWidget);
    expect(find.text('Domain'), findsNothing);

    // Largest card first: Blue (3,600) above Green (2,000).
    expect(
      t.getTopLeft(find.text('Blue card')).dy,
      lessThan(t.getTopLeft(find.text('Green card')).dy),
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('card page chart, first month note, Change the total, new month', (
    t,
  ) async {
    final blue = PayCard(id: 'blue', name: 'Blue card', addedOn: today);
    final checks = [
      for (var i = 1; i <= 6; i++)
        CardCheck(
          cardId: blue.id,
          day: DateTime.utc(2026, 3, i * 2),
          amountMinor: i * 100000,
        ),
    ];

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = AppStore(prefs);
    await store.open(null, null);
    await store.saveCard(blue);
    await store.saveAll([
      item('Gym', DateTime.utc(2026, 3, 5), price: 400000, cardId: blue.id),
      item(
        'Domain',
        DateTime.utc(2026, 6, 1),
        price: 99900,
        cycle: BillingCycle.yearly,
        cardId: blue.id,
      ),
    ]);
    for (final c in checks) {
      await store.check(c.cardId, c.day, c.amountMinor);
    }

    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light, phone: true),
        home: CardPage(
          store: store,
          reminders: Reminders(prefs),
          today: today,
          id: blue.id,
        ),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('Your totals'), findsOneWidget);
    expect(
      find.text('The plan may be low this month, because the card is new.'),
      findsOneWidget,
    );
    expect(
      find.text('₹2,000 over the ₹4,000 you planned.'),
      findsOneWidget,
    );
    // 6 checks: starts scrolled to newest (12 Mar), oldest (2 Mar) off-screen or to the left.
    expect(find.text('12 Mar'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('Next Mon 1 June'),
      150,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .last,
    );
    expect(find.text('Next Mon 1 June'), findsOneWidget);

    // Change the total for this card only, then return here.
    await tap(t, 'Change the total');
    expect(find.text('What’s on Blue card?'), findsOneWidget);
    await tap(t, '3');
    await tap(t, '000');
    await tap(t, 'Next');
    expect(find.byType(CardPage), findsOneWidget);
    expect(find.text('₹3,000'), findsWidgets);

    // New month starts from the plan again (4,000).
    final april = DateTime.utc(2026, 4, 1);
    expect(store.month(april).of(blue.id)!.amountMinor, 400000);
    expect(t.takeException(), isNull);
  });

  for (final (size, text) in const [
    (Size(360, 600), 1.3),
    (Size(390, 844), 2.0),
    (Size(844, 390), 1.0),
    (Size(768, 1024), 1.3),
  ]) {
    testWidgets('MonthPage and CardPage fit ${size.width.round()}x'
        '${size.height.round()} at ${text}x text', (t) async {
      final blue = PayCard(id: 'blue', name: 'Blue card', addedOn: lastMonth);
      final store = await open(
        t,
        size: size,
        text: text,
        cards: [blue],
        items: [
          item(
            'A subscription with quite a long name',
            DateTime.utc(2026, 3, 20),
            price: 123456750,
            cardId: blue.id,
          ),
          item('Rent', DateTime.utc(2026, 3, 24), price: 1800000),
        ],
        checks: [CardCheck(cardId: blue.id, day: today, amountMinor: 123456750)],
      );
      await tap(t, 'See all 2');
      await t.tap(find.textContaining('due in March').last);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await tap(t, 'Blue card');
      expect(t.takeException(), isNull);
      expect(store.cards, hasLength(1));
    });
  }
}
