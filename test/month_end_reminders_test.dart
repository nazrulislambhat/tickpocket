import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickpocket/core/billing.dart';
import 'package:tickpocket/core/cards.dart';
import 'package:tickpocket/core/money.dart';
import 'package:tickpocket/services/reminder_style.dart';
import 'package:tickpocket/services/reminders.dart';

void main() {
  DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);

  Subscription bill(
    String id,
    String name,
    int day, {
    int price = 100000,
    String? cardId,
    BillingCycle cycle = BillingCycle.monthly,
  }) => Subscription(
    id: id,
    name: name,
    amountMinor: price,
    cycle: cycle,
    anchor: d(2026, 1, day),
    color: neutralTile,
    cardId: cardId,
    reminders: const [0],
  );

  test('lastWorkingDay skips Saturdays and Sundays', () {
    // 2026-03-31 is Tuesday -> stays 31.
    expect(lastWorkingDay(2026, 3), d(2026, 3, 31));
    // 2026-05-31 is Sunday -> Friday 29.
    expect(lastWorkingDay(2026, 5), d(2026, 5, 29));
    // 2026-10-31 is Saturday -> Friday 30.
    expect(lastWorkingDay(2026, 10), d(2026, 10, 30));
    // 2026-02-28 is Saturday -> Friday 27.
    expect(lastWorkingDay(2026, 2), d(2026, 2, 27));
    // 2028-02-29 is Tuesday (leap year) -> stays 29.
    expect(lastWorkingDay(2028, 2), d(2028, 2, 29));
  });

  test('planMonthEndReminders summarizes bills, cards, and over plan', () {
    final blue = PayCard(id: 'b', name: 'Blue card', addedOn: d(2026, 1, 1));
    final green = PayCard(id: 'g', name: 'Green card', addedOn: d(2026, 1, 1));
    final items = [
      bill('rent', 'Rent', 1, price: 1800000),
      bill('net', 'Broadband', 5, price: 100000),
      bill('gym', 'Gym', 10, price: 200000, cardId: blue.id),
      bill('music', 'Music', 12, price: 50000, cardId: green.id),
    ];
    final checks = [
      CardCheck(cardId: blue.id, day: d(2026, 3, 22), amountMinor: 260000),
      CardCheck(cardId: green.id, day: d(2026, 3, 22), amountMinor: 50000),
    ];

    final out = planMonthEndReminders(
      items: items,
      cards: [blue, green],
      checks: checks,
      now: DateTime(2026, 3, 15, 10, 0),
      minuteOfDay: 1080,
      months: 2,
    );
    expect(out, hasLength(2));
    final march = out.first;
    expect(march.fireAt, DateTime.utc(2026, 3, 31, 18, 0));
    expect(march.billsMinor, 1900000);
    expect(march.billsCount, 2);
    expect(march.cardsMinor, 310000);
    expect(march.cardsCount, 2);
    expect(march.dueMinor, 2210000);
    expect(march.differenceMinor, 60000);

    final (title, body) = monthEndReminderText(
      march,
      currency: Currency.inr,
      hidePrices: false,
    );
    expect(title, 'March summary');
    expect(body, contains('₹22,100 total'));
    expect(body, contains('₹19,000 in bills (2 bills)'));
    expect(body, contains('₹3,100 across 2 cards'));
    expect(body, contains('₹600 over plan.'));

    final (_, hidden) = monthEndReminderText(
      march,
      currency: Currency.inr,
      hidePrices: true,
    );
    expect(hidden, 'Your March bill and expense summary is ready.');
  });

  test('monthEndReminderText handles bills only and cards only', () {
    final billsOnly = MonthEndReminder(
      fireAt: DateTime.utc(2026, 3, 31, 18),
      year: 2026,
      month: 3,
      dueMinor: 500000,
      billsMinor: 500000,
      billsCount: 1,
      cardsMinor: 0,
      cardsCount: 0,
      differenceMinor: 0,
    );
    expect(
      monthEndReminderText(billsOnly, currency: Currency.inr, hidePrices: false).$2,
      '₹5,000 in 1 bill this month.',
    );

    final cardsOnly = MonthEndReminder(
      fireAt: DateTime.utc(2026, 3, 31, 18),
      year: 2026,
      month: 3,
      dueMinor: 300000,
      billsMinor: 0,
      billsCount: 0,
      cardsMinor: 300000,
      cardsCount: 1,
      differenceMinor: -20000,
    );
    expect(
      monthEndReminderText(cardsOnly, currency: Currency.inr, hidePrices: false).$2,
      '₹3,000 across 1 card this month. ₹200 under plan.',
    );
  });

  test('planAllReminders keeps Sunday and month-end reminders under 200', () {
    final blue = PayCard(id: 'b', name: 'Blue card', addedOn: d(2026, 1, 1));
    final many = [
      for (var i = 0; i < 60; i++)
        Subscription(
          id: 's$i',
          name: 'Bill $i',
          amountMinor: 10000,
          cycle: BillingCycle.weekly,
          anchor: d(2026, 3, 1 + (i % 7)),
          color: neutralTile,
          reminders: const [2880, 1440, 0],
        ),
    ];

    final all = planAllReminders(
      items: many,
      cards: [blue],
      checks: const [],
      now: DateTime(2026, 3, 2, 9, 0),
      sundayMinute: 660,
      monthEndOn: true,
      monthEndMinute: 1080,
    );
    expect(all.sundays, hasLength(8));
    expect(all.monthEnds, hasLength(3));
    expect(all.items.length + all.sundays.length + all.monthEnds.length, 200);
  });

  test('ReminderStyle persists monthEndOn and monthEndMinute', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const s = ReminderStyle(monthEndOn: false, monthEndMinute: 1140);
    await s.write(prefs);
    final back = ReminderStyle.read(prefs);
    expect(back.monthEndOn, isFalse);
    expect(back.monthEndMinute, 1140);
  });

  test('handleOpen routes month_end notifications to summaryOpened', () {
    final r = Reminders();
    r.handleOpen(
      NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        payload: jsonEncode({'kind': 'month_end', 'year': 2026, 'month': 5}),
      ),
    );
    expect(r.summaryOpened.value, d(2026, 5, 29));
  });
}
