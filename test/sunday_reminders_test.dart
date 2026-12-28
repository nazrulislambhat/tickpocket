import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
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
  final sundayMorning = DateTime.utc(2026, 3, 15, 9, 0);
  final sunday = DateTime.utc(2026, 3, 15);
  final lastMonth = DateTime.utc(2026, 2, 1);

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

  Subscription sub(
    String name,
    DateTime anchor, {
    int price = 100000,
    String? cardId,
    List<int> reminders = const [2880, 1440, 0],
  }) => Subscription(
    id: AppStore.newId(),
    name: name,
    amountMinor: price,
    cycle: BillingCycle.monthly,
    anchor: anchor,
    color: neutralTile,
    reminders: reminders,
    cardId: cardId,
  );

  test('schedules the next 8 Sundays at the chosen time', () {
    final blue = PayCard(id: 'b', name: 'Blue card', addedOn: lastMonth);
    final green = PayCard(id: 'g', name: 'Green card', addedOn: lastMonth);
    final out = planSundayReminders(
      items: [
        sub('Gym', DateTime.utc(2026, 3, 20), price: 400000, cardId: blue.id),
        sub('Rent', DateTime.utc(2026, 3, 25), price: 1000000),
      ],
      cards: [blue, green],
      checks: const [],
      now: sundayMorning,
      minuteOfDay: 660, // 11:00 am
    );
    expect(out, hasLength(8));
    expect(out.first.fireAt, DateTime.utc(2026, 3, 15, 11, 0));
    expect(out.first.count, 2);
    expect(out.first.dueMinor, 1400000);
    expect(out.first.month, 3);
    // Crosses into April on the 4th Sunday (2026-04-05).
    expect(out[3].fireAt, DateTime.utc(2026, 4, 5, 11, 0));
    expect(out[3].month, 4);
  });

  test('skips when no card asks, when checked today, or when put off', () {
    final quietCard = PayCard(
      id: 'q',
      name: 'Quiet card',
      addedOn: lastMonth,
      askSunday: false,
    );
    expect(
      planSundayReminders(
        items: const [],
        cards: [quietCard],
        checks: const [],
        now: sundayMorning,
        minuteOfDay: 660,
      ),
      isEmpty,
    );

    final blue = PayCard(id: 'b', name: 'Blue card', addedOn: lastMonth);
    final green = PayCard(id: 'g', name: 'Green card', addedOn: lastMonth);

    // Every card checked today -> skips today, keeps next 8 Sundays.
    final afterAll = planSundayReminders(
      items: const [],
      cards: [blue, green],
      checks: [
        CardCheck(cardId: blue.id, day: sunday, amountMinor: 100),
        CardCheck(cardId: green.id, day: sunday, amountMinor: 200),
      ],
      now: sundayMorning,
      minuteOfDay: 660,
    );
    expect(afterAll, hasLength(8));
    expect(afterAll.first.fireAt, DateTime.utc(2026, 3, 22, 11, 0));

    // Only one card checked today -> today still reminds for the remaining 1.
    final afterOne = planSundayReminders(
      items: const [],
      cards: [blue, green],
      checks: [CardCheck(cardId: blue.id, day: sunday, amountMinor: 100)],
      now: sundayMorning,
      minuteOfDay: 660,
    );
    expect(afterOne.first.fireAt, DateTime.utc(2026, 3, 15, 11, 0));
    expect(afterOne.first.count, 1);
    expect(afterOne[1].count, 2);

    // Put off for today ("Later") -> skips today, resumes next Sunday.
    final putOff = planSundayReminders(
      items: const [],
      cards: [blue, green],
      checks: const [],
      now: sundayMorning,
      minuteOfDay: 660,
      askOn: sunday.add(const Duration(days: 1)),
    );
    expect(putOff, hasLength(8));
    expect(putOff.first.fireAt, DateTime.utc(2026, 3, 22, 11, 0));
  });

  test('reminder text respects hidePrices', () {
    expect(
      sundayReminderText(
        count: 4,
        dueMinor: 4000000,
        month: 3,
        currency: Currency.inr,
        hidePrices: false,
      ),
      ('What’s on your cards?', '4 to check. ₹40,000 due in March.'),
    );
    expect(
      sundayReminderText(
        count: 4,
        dueMinor: 4000000,
        month: 3,
        currency: Currency.inr,
        hidePrices: true,
      ),
      ('What’s on your cards?', '4 to check.'),
    );
  });

  test('300 item reminders leave room for Sunday reminders within 200', () {
    final blue = PayCard(id: 'b', name: 'Blue card', addedOn: lastMonth);
    final items = [
      for (var i = 0; i < 100; i++)
        sub('Item $i', DateTime.utc(2026, 3, 16 + (i % 15))),
    ];
    expect(planReminders(items, sundayMorning, limit: 400).length, greaterThan(250));

    final all = planAllReminders(
      items: items,
      cards: [blue],
      checks: const [],
      now: sundayMorning,
      sundayMinute: 660,
    );
    expect(all.sundays, hasLength(8));
    expect(all.items.length + all.sundays.length, 200);
    expect(all.items, hasLength(192));

    // With an extra reserved slot for "Later today" snooze.
    final withSnooze = planAllReminders(
      items: items,
      cards: [blue],
      checks: const [],
      now: sundayMorning,
      sundayMinute: 660,
      extraReserved: 1,
    );
    expect(withSnooze.sundays, hasLength(8));
    expect(withSnooze.items.length + withSnooze.sundays.length + 1, 200);
  });

  test('payload open handles both card reminders and old sub payloads', () {
    final r = Reminders();
    r.handleOpen(
      NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        payload: jsonEncode({'kind': 'cards', 'count': 2}),
      ),
    );
    expect(r.cardsOpened.value, isTrue);
    expect(r.opened.value, isNull);

    r.handleOpen(
      NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        actionId: 'cancel',
        payload: jsonEncode({'sub': 'gym-id'}),
      ),
    );
    expect(r.opened.value, (sub: 'gym-id', cancel: true));
  });

  testWidgets('tapping Start on a card notification opens CheckPage', (t) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = AppStore(prefs);
    await store.open(null, null);
    final blue = PayCard(id: 'b', name: 'Blue card', addedOn: lastMonth);
    await store.saveCard(blue);
    final r = Reminders(prefs);

    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light, phone: true),
        home: AppShell(
          store: store,
          session: AppSession(store),
          reminders: r,
          today: sunday,
        ),
      ),
    );
    await t.pumpAndSettle();

    r.handleOpen(
      NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        actionId: 'cards_start',
        payload: jsonEncode({'kind': 'cards', 'count': 1}),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(CheckPage), findsOneWidget);
    expect(find.text('What’s on Blue card?'), findsOneWidget);
    expect(r.cardsOpened.value, isFalse);
  });
}
