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
import 'package:tickpocket/ui/blocks/keep_safe.dart';
import 'package:tickpocket/ui/cards_page.dart';
import 'package:tickpocket/ui/days/home.dart';
import 'package:tickpocket/ui/shell.dart';
import 'package:tickpocket/ui/theme.dart';
import 'package:tickpocket/ui/top_nav.dart';

const _phone = Size(390, 844);

void main() {
  final today = DateTime.utc(2026, 3, 7);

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

  Subscription item(String name, int day, int rupees, {String? card}) =>
      Subscription(
        id: name,
        name: name,
        amountMinor: rupees * 100,
        cycle: BillingCycle.monthly,
        anchor: DateTime.utc(2026, 3, day),
        color: neutralTile,
        reminders: const [2880, 0],
        cardId: card,
      );

  final march = [
    item('Rent', 1, 18000),
    item('Electricity', 5, 1200),
    item('Gym', 9, 1499, card: 'blue'),
    item('Broadband', 12, 999, card: 'blue'),
    item('Car loan', 15, 9500),
    item('Music', 19, 119),
    item('Phone', 22, 399),
  ];
  final blue = PayCard(
    id: 'blue',
    name: 'Blue card',
    addedOn: DateTime.utc(2026, 2, 1),
  );

  Future<AppStore> open(
    WidgetTester t, {
    Size size = _phone,
    double text = 1,
    bool dark = false,
    bool blocks = true,
    DateTime? on,
    List<Subscription> items = const [],
    List<PayCard> cards = const [],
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
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(
          dark ? Brightness.dark : Brightness.light,
          phone: size.width < 900 || size.height < 480,
          blocks: blocks,
        ),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(text)),
          child: child!,
        ),
        home: AppShell(
          store: store,
          session: AppSession(store),
          reminders: Reminders(prefs),
          today: on ?? today,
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

  Finder said(String s) => find.bySemanticsLabel(RegExp(RegExp.escape(s)));

  testWidgets('the Android app on a phone is as it was', (t) async {
    await open(t, items: march, blocks: false);
    expect(find.byType(DaysHome), findsOneWidget);
    expect(find.byType(BottomNav), findsNothing);
  });

  testWidgets('the month on a phone, and keeping one', (t) async {
    final store = await open(t, items: march, cards: [blue]);
    expect(said('₹12,516 still to pay'), findsOneWidget);
    expect(find.text('Gym in\u00A02\u00A0days'), findsOneWidget);
    expect(find.text('₹1,499. Still using it?'), findsOneWidget);
    expect(find.text('2 paid'), findsOneWidget);
    await tap(t, 'Keep');
    expect(store.find('Gym')!.decision, Decision.keep);
    expect(find.text('Keeping Gym.'), findsOneWidget);
    await tap(t, 'Undo');
    expect(store.find('Gym')!.decision, Decision.none);
    expect(t.takeException(), isNull);
  });

  testWidgets('cancelling asks again tomorrow until it is confirmed', (
    t,
  ) async {
    final store = await open(t, items: march);
    await tap(t, 'Cancel');
    expect(find.textContaining('please cancel my gym'), findsOneWidget);
    await tap(t, 'Remind me tomorrow');
    expect(store.find('Gym')!.decision, Decision.cancelling);
    expect(find.textContaining('Gym in'), findsNothing);

    final again = await open(
      t,
      items: [
        item('Gym', 9, 1499).decided(
          Decision.cancelling,
          DateTime.utc(2026, 3, 9),
          DateTime.utc(2026, 3, 8),
        ),
      ],
      on: DateTime.utc(2026, 3, 8),
    );
    expect(find.textContaining('Did they confirm?'), findsOneWidget);
    await tap(t, 'It’s cancelled');
    expect(again.find('Gym')!.cancelled, isTrue);
    expect(find.textContaining('₹17,988 a year stays with you'), findsOne);
    expect(find.text('Nothing due.'), findsOneWidget);
  });

  testWidgets('a payment, its price, and the full list', (t) async {
    final store = await open(t, items: march, cards: [blue]);
    await tap(t, 'Broadband');
    expect(find.textContaining('Broadband takes ₹999'), findsOneWidget);
    await tap(t, 'Edit');
    await t.enterText(find.byType(TextField).first, '1099');
    await t.pumpAndSettle();
    await tap(t, 'Save');
    expect(store.find('Broadband')!.amountMinor, 109900);
    await t.tap(find.byTooltip('Back').last);
    await t.pumpAndSettle();
    await tap(t, '2 paid');
    expect(find.text('Rent'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('starting with nothing, on a phone', (t) async {
    final store = await open(t);
    expect(find.text('What do you pay for?'), findsOneWidget);
    await tap(t, 'Rent');
    await tap(t, 'Gym');
    await tap(t, 'Add 2 payments');
    expect(find.text('1 of 2'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, '18000');
    await t.pumpAndSettle();
    await tap(t, 'Next: Gym');
    // Going back keeps the first and leaves the second picked.
    await t.tap(find.byTooltip('Back').last);
    await t.pumpAndSettle();
    expect(store.items.single.name, 'Rent');
    expect(t.takeException(), isNull);
  });

  testWidgets('starting with nothing, on a computer', (t) async {
    final store = await open(t, size: const Size(1440, 900));
    await tap(t, 'Music');
    await tap(t, 'Add 1 payment');
    await t.enterText(find.byType(TextField).first, '119');
    await t.pumpAndSettle();
    await tap(t, 'Save');
    expect(store.items.single.name, 'Music');
    expect(find.text('What do you pay for?'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('a card on a phone, checked and over its plan', (t) async {
    final store = await open(t, items: march, cards: [blue]);
    await store.check('blue', today, 200000);
    await t.pumpAndSettle();
    await tap(t, 'Cards');
    expect(find.text('₹2,000 more than you planned'), findsOneWidget);
    await tap(t, 'Blue card');
    expect(find.byType(CardBlocksPage), findsOneWidget);
    expect(find.text('Not planned'), findsOneWidget);
    await tap(t, 'Change the total');
    await t.sendKeyEvent(LogicalKeyboardKey.digit0);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(store.checks.single.amountMinor, 0);
    expect(find.text('Not planned'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('blocks can be reached and pressed with the keyboard', (t) async {
    await open(t, size: const Size(1440, 900), items: march);
    for (var i = 0; i < 40; i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pump();
      final at = FocusManager.instance.primaryFocus?.context;
      if (at != null &&
          find
              .descendant(
                of: find.byElementPredicate((e) => e == at),
                matching: find.text('Car loan'),
              )
              .evaluate()
              .isNotEmpty) {
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await t.pumpAndSettle();
        break;
      }
    }
    expect(find.textContaining('Car loan takes ₹9,500'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
  });

  testWidgets('says where a list without an account is', (t) async {
    var asked = 0;
    for (final size in const [Size(320, 600), Size(1440, 900)]) {
      t.view
        ..devicePixelRatio = 1
        ..physicalSize = size;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: buildTheme(Brightness.light),
          home: Scaffold(body: ListView(children: [KeepSafe(onSignIn: () => asked++)])),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Sign in'));
      expect(t.takeException(), isNull);
    }
    expect(asked, 2);
  });

  for (final size in const [
    Size(320, 568),
    Size(390, 844),
    Size(768, 1024),
    Size(844, 390),
    Size(900, 600),
    Size(1100, 700),
    Size(1440, 900),
    Size(1920, 1080),
  ]) {
    for (final (text, dark) in const [(1.0, false), (1.3, true), (2.0, false)]) {
      testWidgets('fits ${size.width.round()}x${size.height.round()} at $text', (
        t,
      ) async {
        final many = [
          ...march,
          for (var i = 0; i < 5; i++)
            item('A payment with quite a long name $i', 10 + i, 1234567),
        ];
        for (final (items, cards) in [
          (march, [blue]),
          (many, [blue, blue.copyNamed('b', 'A card with a rather long name')]),
          (march.take(1).toList(), <PayCard>[]),
          (<Subscription>[], <PayCard>[]),
        ]) {
          final store = await open(
            t,
            size: size,
            text: text,
            dark: dark,
            items: items,
            cards: cards,
            on: DateTime.utc(2026, 3, 8),
          );
          expect(t.takeException(), isNull, reason: '${items.length} items');
          if (cards.isNotEmpty) await store.check('blue', today, 987654);
          await tap(t, 'Cards');
          expect(t.takeException(), isNull, reason: 'cards');
          await t.pumpWidget(const SizedBox());
        }
      });
    }
  }
}

extension on PayCard {
  PayCard copyNamed(String id, String name) =>
      PayCard(id: id, name: name, addedOn: addedOn);
}
