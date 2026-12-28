import 'package:flutter_test/flutter_test.dart';
import 'package:tickpocket/core/billing.dart';
import 'package:tickpocket/core/cards.dart';

DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);

/// Sunday 14 March 2027.
final today = d(2027, 3, 14);

PayCard card(String id, {DateTime? added, bool ask = true}) =>
    PayCard(id: id, name: id, addedOn: added ?? d(2027, 1, 1), askSunday: ask);

Subscription item(
  String name,
  int amount,
  DateTime anchor, {
  String? on,
  BillingCycle cycle = BillingCycle.monthly,
}) => Subscription(
  id: name,
  name: name,
  amountMinor: amount,
  cycle: cycle,
  anchor: anchor,
  color: 0xFF000000,
  cardId: on,
);

CardCheck check(String card, DateTime day, int amount) =>
    CardCheck(cardId: card, day: day, amountMinor: amount);

MonthPlan plan(
  List<Subscription> items, {
  List<PayCard>? cards,
  List<CardCheck> checks = const [],
  DateTime? on,
}) => MonthPlan(
  items: items,
  cards: cards ?? [card('Blue')],
  checks: checks,
  today: on ?? today,
);

void main() {
  final phone = item('Phone', 3000, d(2027, 1, 5), on: 'Blue');
  final music = item('Music', 1000, d(2027, 1, 25), on: 'Blue');
  final rent = item('Rent', 90000, d(2027, 1, 1));

  test('without a total, a card counts as planned', () {
    final p = plan([phone, music, rent]);
    expect(p.of('Blue')!.plannedMinor, 4000);
    expect(p.of('Blue')!.plannedSoFarMinor, 3000);
    expect(p.of('Blue')!.amountMinor, 4000);
    expect(p.looseMinor, 90000);
    expect(p.dueMinor, 94000);
    expect(p.differenceMinor, 0);
  });

  test('after a total, what is still to come is added', () {
    final c = plan(
      [phone, music],
      checks: [check('Blue', today, 3000)],
    ).of('Blue')!;
    expect(c.amountMinor, 4000);
    expect(c.differenceMinor, 0);
    expect(c.warns, isFalse);

    // Over already, although the total is still below the whole plan.
    final over = plan(
      [phone, music],
      checks: [check('Blue', today, 3500)],
    ).of('Blue')!;
    expect(over.amountMinor, 4500);
    expect(over.overMinor, 500);
    expect(over.warns, isTrue);

    final under = plan(
      [phone, music],
      checks: [check('Blue', today, 2000)],
    ).of('Blue')!;
    expect(under.differenceMinor, -1000);
    expect(under.overMinor, 0);
  });

  test('a payment on the day of the total is already in it', () {
    final same = item('Net', 700, today, on: 'Blue');
    final c = plan([same], checks: [check('Blue', today, 700)]).of('Blue')!;
    expect(c.plannedSoFarMinor, 700);
    expect(c.amountMinor, 700);
  });

  test('a newer total replaces the older one', () {
    final checks = [
      check('Blue', today, 5000),
      check('Blue', d(2027, 3, 7), 3000),
    ];
    final c = plan([phone], checks: checks).of('Blue')!;
    expect(c.amountMinor, 5000);
    expect([for (final x in c.checks) x.amountMinor], [3000, 5000]);
  });

  test('an entered 0 is a real total', () {
    final c = plan([phone], checks: [check('Blue', today, 0)]).of('Blue')!;
    expect(c.plannedMinor, 3000);
    expect(c.amountMinor, 0);
    expect(c.differenceMinor, -3000);
  });

  test('nothing is counted twice, and nothing is lost', () {
    final p = plan(
      [
        phone,
        rent,
        item('Tea', 200, d(2027, 3, 20), on: 'Green'),
        item('Lost', 50, d(2027, 3, 20), on: 'A card that is not here'),
      ],
      cards: [card('Blue'), card('Green')],
      checks: [check('Blue', today, 3300)],
    );
    expect(p.of('Blue')!.amountMinor, 3300);
    expect(p.of('Green')!.amountMinor, 200);
    expect(p.looseMinor, 90050);
    expect(p.dueMinor, 3300 + 200 + 90050);
    expect(p.differenceMinor, 300);
  });

  test('a new month starts from the plan, and keeps the old totals', () {
    final checks = [check('Blue', d(2027, 3, 28), 9000)];
    final april = plan([phone, music], checks: checks, on: d(2027, 4, 1));
    expect(april.of('Blue')!.last, isNull);
    expect(april.of('Blue')!.amountMinor, 4000);
    final march = plan([phone, music], checks: checks, on: d(2027, 3, 31));
    expect(march.of('Blue')!.amountMinor, 9000);
  });

  test('weekly, yearly and one-time items on a card', () {
    final c = plan([
      // 1, 8, 15, 22 and 29 March.
      item('Milk', 100, d(2027, 2, 1), on: 'Blue', cycle: BillingCycle.weekly),
      item('Site', 800, d(2026, 3, 9), on: 'Blue', cycle: BillingCycle.yearly),
      item('Club', 5000, d(2026, 7, 9), on: 'Blue', cycle: BillingCycle.yearly),
      item('Bag', 60, d(2027, 3, 3), on: 'Blue', cycle: BillingCycle.once),
    ]).of('Blue')!;
    expect(c.plannedMinor, 5 * 100 + 800 + 60);
    expect(c.items, hasLength(4));
  });

  test('a cancelled item leaves the plan', () {
    final gone = music.decided(Decision.cancelled, d(2027, 3, 25));
    expect(gone.cardId, 'Blue');
    expect(plan([phone, gone]).of('Blue')!.plannedMinor, 3000);
  });

  test('the red screen needs a plan and a whole month', () {
    CardMonth on(PayCard c, List<Subscription> items) => plan(
      items,
      cards: [c],
      checks: [check('Blue', today, 7000)],
    ).of('Blue')!;
    expect(on(card('Blue'), [phone]).warns, isTrue);
    expect(on(card('Blue'), []).warns, isFalse);
    expect(on(card('Blue'), []).differenceMinor, 7000);
    expect(on(card('Blue', added: d(2027, 3, 2)), [phone]).warns, isFalse);
    expect(on(card('Blue', added: d(2027, 2, 28)), [phone]).warns, isTrue);
  });

  test('which cards still need a total this week', () {
    expect(sundayOf(today), today);
    expect(sundayOf(d(2027, 3, 20)), today);
    expect(sundayOf(d(2027, 3, 21)), d(2027, 3, 21));

    List<String> waiting(DateTime on, [List<CardCheck> checks = const []]) => [
      for (final c in plan(
        [],
        cards: [
          card('Blue'),
          card('Green'),
          card('Quiet', ask: false),
          card('New', added: d(2027, 3, 16)),
        ],
        checks: checks,
        on: on,
      ).toCheck)
        c.card.id,
    ];
    expect(waiting(today, [check('Blue', d(2027, 3, 13), 1)]), [
      'Blue',
      'Green',
    ]);
    // Stopped halfway, and carried on later that week.
    expect(waiting(d(2027, 3, 17), [check('Blue', today, 1)]), ['Green']);
    expect(waiting(d(2027, 3, 21)), ['Blue', 'Green', 'New']);
  });

  test('an item from before cards does not clear the one in the account', () {
    final old = phone.toJson()..remove('card_id');
    final read = Subscription.fromJson(old);
    expect(read.toJson().containsKey('card_id'), isFalse);
    expect(
      read.decided(Decision.keep).toJson().containsKey('card_id'),
      isFalse,
    );
    expect(read.onCard('Blue').toJson()['card_id'], 'Blue');
    expect(phone.onCard(null).toJson(), containsPair('card_id', null));
  });
}
