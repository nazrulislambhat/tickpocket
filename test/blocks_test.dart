import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tickpocket/core/billing.dart';
import 'package:tickpocket/core/blocks.dart';
import 'package:tickpocket/core/cards.dart';
import 'package:tickpocket/core/dates.dart';
import 'package:tickpocket/core/things.dart';

void main() {
  setUpAll(() {
    Things.instance = Things.parse(
      File('assets/icons/things.json').readAsStringSync(),
    );
  });

  final today = DateTime.utc(2027, 3, 6);
  Subscription item(
    String name,
    int day,
    int price, {
    BillingCycle cycle = BillingCycle.monthly,
    int month = 3,
    Decision decision = Decision.none,
    DateTime? on,
  }) {
    final s = Subscription(
      id: name.toLowerCase(),
      name: name,
      amountMinor: price * 100,
      cycle: cycle,
      anchor: DateTime.utc(2027, month, day),
      color: neutralTile,
    );
    return decision == Decision.none ? s : s.decided(decision, on);
  }

  final march = [
    item('Rent', 1, 18000),
    item('Electricity', 5, 1200),
    item('Gym', 8, 1499),
    item('Broadband', 12, 999),
    item('Car loan', 15, 9500),
    item('Music', 19, 119),
    item('Phone', 22, 399),
  ];

  test('rows are twos, then threes, and nothing is left out', () {
    expect(blockRows(0), isEmpty);
    expect(blockRows(1), [1]);
    expect(blockRows(2), [2]);
    expect(blockRows(5), [2, 3]);
    expect(blockRows(10), [2, 2, 3, 3]);
    for (var n = 0; n < 60; n++) {
      for (final most in [1, 2, 3]) {
        final rows = blockRows(n, most: most);
        expect(rows.fold<int>(0, (a, b) => a + b), n, reason: '$n by $most');
        expect(rows.every((r) => r <= most), isTrue, reason: '$n by $most');
      }
      // A row never holds bigger blocks than the one above it.
      final rows = blockRows(n);
      if (n > 4) {
        for (var i = 1; i < rows.length; i++) {
          expect(rows[i], greaterThanOrEqualTo(rows[i - 1]), reason: '$n');
        }
      }
    }
  });

  test('colours are shared out, and the same in any order', () {
    final hues = paymentHues(march);
    expect(hues, paymentHues(march.reversed));
    expect(hues['gym'], BlockHue.violet);
    expect(hues.values.toSet(), hasLength(march.length));
    final many = [for (var i = 0; i < 40; i++) item('Thing $i', 3, 10)];
    final counts = <BlockHue, int>{};
    for (final h in paymentHues(many).values) {
      counts[h] = (counts[h] ?? 0) + 1;
    }
    expect(counts.values.toSet(), {5});
  });

  test('a card named after a colour gets it', () {
    PayCard card(String id, String name) =>
        PayCard(id: id, name: name, addedOn: today);
    final hues = cardHues([
      card('a', 'Travel'),
      card('b', 'Green card'),
      card('c', 'My blue one'),
    ]);
    expect(hues['b'], BlockHue.green);
    expect(hues['c'], BlockHue.blue);
    expect(hues.values.toSet(), hasLength(3));
  });

  test('what is still to pay, with the dearest first', () {
    final m = MonthBlocks(march, today);
    expect(m.toPayMinor, 1251600);
    expect(m.paidMinor, 1920000);
    expect(m.first!.sub.name, 'Gym');
    expect(m.rest.map((x) => x.sub.name), [
      'Car loan', 'Broadband', 'Phone', 'Music', //
    ]);
    expect(m.paid.map((x) => x.sub.name), ['Rent', 'Electricity']);
    expect(m.allPaid, isFalse);
  });

  test('paying early moves it to paid', () {
    final m = MonthBlocks([
      item(
        'Rent',
        8,
        100,
        decision: Decision.paid,
        on: DateTime.utc(2027, 3, 8),
      ),
      item('Phone', 20, 40),
    ], today);
    expect(m.paid.single.sub.name, 'Rent');
    expect(m.toPayMinor, 4000);
  });

  test('a weekly payment counts each time that is left', () {
    final m = MonthBlocks([
      item('Tiffin', 1, 50, cycle: BillingCycle.weekly),
      item('Rent', 7, 100),
    ], today);
    // 1 March is gone; 8, 15, 22 and 29 are left.
    expect(m.toPayMinor, 4 * 5000 + 10000);
    expect(m.paidMinor, 5000);
  });

  test('one put off since last month still counts', () {
    final late = item(
      'Water bill',
      25,
      300,
      month: 2,
      decision: Decision.later,
      on: DateTime.utc(2027, 2, 25),
    );
    final m = MonthBlocks([late], today);
    expect(m.first!.sub.name, 'Water bill');
    expect(m.toPayMinor, 2 * 30000);
  });

  test('all paid, with what comes next', () {
    final end = DateTime.utc(2027, 3, 31);
    final m = MonthBlocks([
      for (final s in march) s.decided(Decision.keep, s.nextOpen(end)),
    ], end);
    expect(m.toPayMinor, 0);
    expect(m.paidMinor, 3171600);
    expect(m.allPaid, isTrue);
    expect(m.next!.sub.name, 'Rent');
    expect(MonthBlocks(const [], today).next, isNull);
  });

  test('ordinals', () {
    expect(
      [1, 2, 3, 4, 11, 12, 13, 21, 22, 23, 31].map(ordinal).join(' '),
      '1st 2nd 3rd 4th 11th 12th 13th 21st 22nd 23rd 31st',
    );
  });
}
