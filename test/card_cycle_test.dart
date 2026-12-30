import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tickpocket/core/billing.dart';
import 'package:tickpocket/core/cards.dart';
import 'package:tickpocket/core/money.dart';
import 'package:tickpocket/services/reminders.dart';

void main() {
  DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);

  Subscription sub(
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

  test('clampedDay handles short months and leap years', () {
    expect(clampedDay(2026, 2, 31), d(2026, 2, 28));
    expect(clampedDay(2028, 2, 31), d(2028, 2, 29));
    expect(clampedDay(2026, 4, 31), d(2026, 4, 30));
    expect(clampedDay(2026, 3, 20), d(2026, 3, 20));
  });

  test('statementWindowOf computes open window and due date wrap-around', () {
    final blue = PayCard(
      id: 'b',
      name: 'Blue card',
      addedOn: d(2026, 1, 1),
      statementDay: 20,
      dueDay: 5,
    );

    // Before close day (12 Mar): 21 Feb - 20 Mar, due 5 Apr.
    final before = statementWindowOf(blue, d(2026, 3, 12))!;
    expect(before.start, d(2026, 2, 21));
    expect(before.close, d(2026, 3, 20));
    expect(before.due, d(2026, 4, 5));

    // Exact close day (20 Mar) belongs to statement closing that day.
    final onClose = statementWindowOf(blue, d(2026, 3, 20))!;
    expect(onClose.close, d(2026, 3, 20));
    expect(onClose.due, d(2026, 4, 5));

    // After close day (25 Mar): rolls into 21 Mar - 20 Apr, due 5 May.
    final after = statementWindowOf(blue, d(2026, 3, 25))!;
    expect(after.start, d(2026, 3, 21));
    expect(after.close, d(2026, 4, 20));
    expect(after.due, d(2026, 5, 5));
    expect(billDueDateFor(blue, d(2026, 3, 25)), d(2026, 5, 5));

    // Same-month due (closes 2nd, due 22nd -> same month).
    final sameMonth = PayCard(
      id: 's',
      name: 'Green card',
      addedOn: d(2026, 1, 1),
      statementDay: 2,
      dueDay: 22,
    );
    final smw = statementWindowOf(sameMonth, d(2026, 3, 1))!;
    expect(smw.close, d(2026, 3, 2));
    expect(smw.due, d(2026, 3, 22));

    // Card without statementDay returns null.
    final plain = PayCard(id: 'p', name: 'Plain', addedOn: d(2026, 1, 1));
    expect(statementWindowOf(plain, d(2026, 3, 12)), isNull);
  });

  test('PayCard json round trips cycle fields and tolerates old rows', () {
    final c = PayCard(
      id: 'b',
      name: 'Blue card',
      addedOn: d(2026, 1, 1),
      statementDay: 20,
      dueDay: 5,
    );
    final back = PayCard.fromJson(c.toJson());
    expect(back.statementDay, 20);
    expect(back.dueDay, 5);

    final old = PayCard.fromJson({
      'id': 'old',
      'name': 'Old card',
      'added_on': '2026-01-01',
    });
    expect(old.statementDay, isNull);
    expect(old.dueDay, isNull);
    expect(old.hasCycle, isFalse);
  });

  test('CardMonth statementPayments splits charges around close day', () {
    final blue = PayCard(
      id: 'b',
      name: 'Blue card',
      addedOn: d(2026, 1, 1),
      statementDay: 20,
      dueDay: 5,
    );
    final items = [
      sub('cloud', 'Cloud', 12, price: 120000, cardId: blue.id),
      sub('music', 'Music', 25, price: 11900, cardId: blue.id),
    ];
    final cm = CardMonth(blue, items, const [], d(2026, 3, 15));
    // Window is 21 Feb - 20 Mar: includes Music (25 Feb) and Cloud (12 Mar).
    expect(cm.statementPayments.map((r) => '${r.sub.id}@${r.date.month}-${r.date.day}'), [
      'music@2-25',
      'cloud@3-12',
    ]);
    expect(cm.statementPlannedMinor, 131900);
  });

  test('planCardDueReminders schedules 3 days before due date and respects hidePrices', () {
    final blue = PayCard(
      id: 'b',
      name: 'Blue card',
      addedOn: d(2026, 1, 1),
      statementDay: 20,
      dueDay: 5,
    );
    final items = [
      sub('cloud', 'Cloud', 12, price: 120000, cardId: blue.id),
    ];
    final dues = planCardDueReminders(
      items: items,
      cards: [blue],
      checks: const [],
      now: DateTime(2026, 3, 10, 9),
      months: 2,
    );
    expect(dues, hasLength(2));
    expect(dues.first.dueDate, d(2026, 4, 5));
    expect(dues.first.fireAt, DateTime.utc(2026, 4, 2, 10, 0));
    expect(dues.first.amountMinor, 120000);

    expect(
      cardDueReminderText(
        dues.first,
        currency: Currency.inr,
        hidePrices: false,
        shownOn: dues.first.fireAt,
      ),
      ('Blue card bill due in 3 days', '₹1,200 due on 5 April. Paid it?'),
    );
    expect(
      cardDueReminderText(
        dues.first,
        currency: Currency.inr,
        hidePrices: true,
        shownOn: dues.first.fireAt,
      ).$2,
      'Due on 5 April. Paid it?',
    );
  });

  test('reminderText includes card name and bill due date', () {
    expect(
      reminderText(
        name: 'Music',
        kind: Reminding.keep,
        date: d(2026, 3, 25),
        shownOn: DateTime.utc(2026, 3, 22, 9),
        price: '₹119',
        cardName: 'Blue card',
        billDue: '5 May',
      ),
      (
        '3 days until Music',
        'Takes ₹119 on Wednesday on Blue card (5 May bill). Still using it?',
      ),
    );
  });

  test('planAllReminders keeps sundays, monthEnds, and cardDues within 200', () {
    final blue = PayCard(
      id: 'b',
      name: 'Blue card',
      addedOn: d(2026, 1, 1),
      statementDay: 20,
      dueDay: 5,
    );
    final many = [
      for (var i = 0; i < 60; i++)
        Subscription(
          id: 's$i',
          name: 'Bill $i',
          amountMinor: 10000,
          cycle: BillingCycle.weekly,
          anchor: d(2026, 3, 1 + (i % 7)),
          color: neutralTile,
          cardId: i == 0 ? blue.id : null,
          reminders: const [2880, 1440, 0],
        ),
    ];
    final all = planAllReminders(
      items: many,
      cards: [blue],
      checks: const [],
      now: DateTime(2026, 3, 2, 9),
      sundayMinute: 660,
      monthEndOn: true,
      monthEndMinute: 1080,
      cardDueOn: true,
    );
    expect(all.sundays, hasLength(8));
    expect(all.monthEnds, hasLength(3));
    expect(all.cardDues, hasLength(3));
    expect(
      all.items.length +
          all.sundays.length +
          all.monthEnds.length +
          all.cardDues.length,
      200,
    );
  });

  test('handleOpen routes card_due notifications to cardDueOpened', () {
    final r = Reminders();
    r.handleOpen(
      NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        payload: jsonEncode({'kind': 'card_due', 'cardId': 'blue-id'}),
      ),
    );
    expect(r.cardDueOpened.value, 'blue-id');
  });
}
