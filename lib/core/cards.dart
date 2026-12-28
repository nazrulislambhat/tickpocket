/// Credit cards and the Sunday check. Pure Dart, like billing.dart.
///
/// A card's plan is worked out from the payments on it. Once a week the person
/// enters the card's full total for the month so far, and the two are compared.
library;

import 'billing.dart';
import 'dates.dart';
import 'money.dart';

/// Only a name and an icon. Never a card number, an expiry date or a login.
class PayCard {
  const PayCard({
    required this.id,
    required this.name,
    required this.addedOn,
    this.logo = '',
    this.askSunday = true,
    this.editedAt,
  });

  final String id;
  final String name;

  /// See LogoRef in services/logos.dart. Empty means automatic.
  final String logo;

  /// Whether to ask for its total every Sunday.
  final bool askSunday;
  final DateTime addedOn;
  final DateTime? editedAt;

  PayCard withId(String newId) => PayCard.fromJson({...toJson(), 'id': newId});

  PayCard editedOn(DateTime when) => PayCard.fromJson({
    ...toJson(),
    'edited_at': when.toUtc().toIso8601String(),
  });

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'logo': logo,
    'ask_sunday': askSunday,
    'added_on': isoDate(addedOn),
    if (editedAt case final at?) 'edited_at': at.toIso8601String(),
  };

  factory PayCard.fromJson(Map<String, dynamic> j) => PayCard(
    id: j['id'] as String,
    name: j['name'] as String,
    logo: j['logo'] as String? ?? '',
    askSunday: j['ask_sunday'] as bool? ?? true,
    addedOn: dateOnly(DateTime.parse(j['added_on'] as String)),
    editedAt: DateTime.tryParse(j['edited_at'] as String? ?? '')?.toUtc(),
  );
}

/// The full total on a card for the month so far, as entered on [day]. There is
/// one per card and day.
class CardCheck {
  const CardCheck({
    required this.cardId,
    required this.day,
    required this.amountMinor,
    this.editedAt,
  });

  final String cardId;
  final DateTime day;
  final int amountMinor;
  final DateTime? editedAt;

  String get key => '$cardId@${isoDate(day)}';

  CardCheck onCard(String newCard) =>
      CardCheck.fromJson({...toJson(), 'card_id': newCard});

  CardCheck editedOn(DateTime when) => CardCheck.fromJson({
    ...toJson(),
    'edited_at': when.toUtc().toIso8601String(),
  });

  Map<String, Object?> toJson() => {
    'card_id': cardId,
    'checked_on': isoDate(day),
    'amount_minor': amountMinor,
    if (editedAt case final at?) 'edited_at': at.toIso8601String(),
  };

  factory CardCheck.fromJson(Map<String, dynamic> j) => CardCheck(
    cardId: j['card_id'] as String,
    day: dateOnly(DateTime.parse(j['checked_on'] as String)),
    amountMinor: (j['amount_minor'] as num).toInt(),
    editedAt: DateTime.tryParse(j['edited_at'] as String? ?? '')?.toUtc(),
  );
}

/// The Sunday that starts the week [day] is in.
DateTime sundayOf(DateTime day) =>
    dateOnly(day).subtract(Duration(days: day.weekday % 7));

/// One card in the month of [today].
class CardMonth {
  CardMonth(
    this.card,
    Iterable<Subscription> items,
    Iterable<CardCheck> checks,
    this.today,
  ) : items = [
        for (final s in items)
          if (s.cardId == card.id) s,
      ],
      checks = [
        for (final c in checks)
          if (c.cardId == card.id && _sameMonth(c.day, today)) c,
      ]..sort((a, b) => a.day.compareTo(b.day));

  final PayCard card;
  final DateTime today;

  /// The payments on it, including ones with nothing due this month.
  final List<Subscription> items;

  /// This month's totals, oldest first.
  final List<CardCheck> checks;

  late final List<Renewal> payments = renewalsIn(items, YearMonth.of(today));

  /// Everything due on it this month.
  late final int plannedMinor = sumMinor(payments);

  /// The part of the plan that should be on it by the end of today.
  late final int plannedSoFarMinor = sumMinor(
    payments.where((p) => !p.date.isAfter(today)),
  );

  CardCheck? get last => checks.lastOrNull;

  /// The last total and the payments still to come after it, or the plan when
  /// there is no total yet. An entered 0 is a real total.
  late final int amountMinor = switch (last) {
    null => plannedMinor,
    final c =>
      c.amountMinor + sumMinor(payments.where((p) => p.date.isAfter(c.day))),
  };

  /// More than planned, or less when it is below 0.
  int get differenceMinor => amountMinor - plannedMinor;
  int get overMinor => differenceMinor > 0 ? differenceMinor : 0;
  bool get hasPlan => plannedMinor > 0;

  /// Something new has no payments before its first date, so the plan can be too
  /// low in the month a card is added.
  bool get firstMonth => _sameMonth(card.addedOn, today);

  /// Whether to show the red "over" screen.
  bool get warns => hasPlan && overMinor > 0 && !firstMonth;
}

/// Everything due in the month of [today], with each payment counted once.
class MonthPlan {
  MonthPlan({
    required Iterable<Subscription> items,
    required Iterable<PayCard> cards,
    required Iterable<CardCheck> checks,
    required this.today,
  }) : cards = [for (final c in cards) CardMonth(c, items, checks, today)],
       _checks = checks.toList() {
    final known = {for (final c in cards) c.id};
    // An item whose card isn't here still has to be paid.
    loose = renewalsIn([
      for (final s in items)
        if (!known.contains(s.cardId)) s,
    ], YearMonth.of(today));
  }

  final DateTime today;
  final List<CardMonth> cards;
  final List<CardCheck> _checks;

  /// This month's payments that aren't on a card.
  late final List<Renewal> loose;

  int get cardsMinor => cards.fold(0, (sum, c) => sum + c.amountMinor);
  int get looseMinor => sumMinor(loose);
  int get dueMinor => cardsMinor + looseMinor;

  /// More than planned across all cards, or less when it is below 0.
  int get differenceMinor => cards.fold(0, (sum, c) => sum + c.differenceMinor);

  CardMonth? of(String cardId) {
    for (final c in cards) {
      if (c.card.id == cardId) return c;
    }
    return null;
  }

  /// Cards still waiting for this week's total. Stopping halfway leaves the
  /// rest. A card added since Sunday is first asked about the next one.
  List<CardMonth> get toCheck {
    final sunday = sundayOf(today);
    final done = {
      for (final c in _checks)
        if (!c.day.isBefore(sunday)) c.cardId,
    };
    return [
      for (final c in cards)
        if (c.card.askSunday &&
            !c.card.addedOn.isAfter(sunday) &&
            !done.contains(c.card.id))
          c,
    ];
  }
}

bool _sameMonth(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month;

/// One scheduled Sunday card-check reminder.
class SundayReminder {
  const SundayReminder({
    required this.fireAt,
    required this.count,
    required this.dueMinor,
    required this.month,
  });

  /// Wall-clock time in the phone's zone, carried as UTC fields.
  final DateTime fireAt;
  final int count;
  final int dueMinor;
  final int month;
}

/// The next [weeks] Sunday card-check reminders after [now], at [minuteOfDay]
/// (minutes after midnight). Skips Sundays when no card asks, when every card
/// has already been checked for that week, or when put off until [askOn].
List<SundayReminder> planSundayReminders({
  required Iterable<Subscription> items,
  required Iterable<PayCard> cards,
  required Iterable<CardCheck> checks,
  required DateTime now,
  required int minuteOfDay,
  DateTime? askOn,
  int weeks = 8,
}) {
  if (!cards.any((c) => c.askSunday)) return const [];
  final wallNow = DateTime.utc(
    now.year,
    now.month,
    now.day,
    now.hour,
    now.minute,
    now.second,
  );
  final today = dateOnly(now);
  final firstSunday = today.weekday == DateTime.sunday
      ? today
      : sundayOf(today).add(const Duration(days: 7));
  final out = <SundayReminder>[];
  for (var w = 0; out.length < weeks && w <= weeks; w++) {
    final day = firstSunday.add(Duration(days: 7 * w));
    final fireAt = day.add(Duration(minutes: minuteOfDay));
    if (!fireAt.isAfter(wallNow)) continue;
    if (askOn != null && day.isBefore(askOn)) continue;
    final plan = MonthPlan(
      items: items,
      cards: cards,
      checks: checks,
      today: day,
    );
    final count = plan.toCheck.length;
    if (count == 0) continue;
    out.add(
      SundayReminder(
        fireAt: fireAt,
        count: count,
        dueMinor: plan.dueMinor,
        month: day.month,
      ),
    );
  }
  return out;
}

/// The last working day (Monday–Friday) of [year]-[month].
DateTime lastWorkingDay(int year, int month) {
  var d = DateTime.utc(year, month + 1, 0);
  while (d.weekday == DateTime.saturday || d.weekday == DateTime.sunday) {
    d = d.subtract(const Duration(days: 1));
  }
  return d;
}

/// One scheduled last-working-day bill and expense summary reminder.
class MonthEndReminder {
  const MonthEndReminder({
    required this.fireAt,
    required this.year,
    required this.month,
    required this.dueMinor,
    required this.billsMinor,
    required this.billsCount,
    required this.cardsMinor,
    required this.cardsCount,
    required this.differenceMinor,
  });

  /// Wall-clock time in the phone's zone, carried as UTC fields.
  final DateTime fireAt;
  final int year;
  final int month;
  final int dueMinor;
  final int billsMinor;
  final int billsCount;
  final int cardsMinor;
  final int cardsCount;
  final int differenceMinor;
}

/// The next [months] last-working-day summary reminders after [now], at
/// [minuteOfDay] (minutes after midnight). Skips months with nothing due and
/// no cards.
List<MonthEndReminder> planMonthEndReminders({
  required Iterable<Subscription> items,
  required Iterable<PayCard> cards,
  required Iterable<CardCheck> checks,
  required DateTime now,
  required int minuteOfDay,
  int months = 3,
}) {
  final wallNow = DateTime.utc(
    now.year,
    now.month,
    now.day,
    now.hour,
    now.minute,
    now.second,
  );
  final out = <MonthEndReminder>[];
  for (var offset = 0; out.length < months && offset < months + 2; offset++) {
    final probe = DateTime.utc(now.year, now.month + offset, 1);
    final day = lastWorkingDay(probe.year, probe.month);
    final fireAt = day.add(Duration(minutes: minuteOfDay));
    if (!fireAt.isAfter(wallNow)) continue;
    final plan = MonthPlan(
      items: items,
      cards: cards,
      checks: checks,
      today: day,
    );
    if (plan.dueMinor == 0 && plan.cards.isEmpty && plan.loose.isEmpty) {
      continue;
    }
    out.add(
      MonthEndReminder(
        fireAt: fireAt,
        year: day.year,
        month: day.month,
        dueMinor: plan.dueMinor,
        billsMinor: plan.looseMinor,
        billsCount: plan.loose.length,
        cardsMinor: plan.cardsMinor,
        cardsCount: plan.cards.length,
        differenceMinor: plan.differenceMinor,
      ),
    );
  }
  return out;
}

/// Plans item reminders, weekly Sunday card reminders, and last-working-day
/// month-end summary reminders within Android's [limit] without ever dropping
/// Sunday or month-end reminders.
({
  List<PlannedReminder> items,
  List<SundayReminder> sundays,
  List<MonthEndReminder> monthEnds,
})
planAllReminders({
  required Iterable<Subscription> items,
  required Iterable<PayCard> cards,
  required Iterable<CardCheck> checks,
  required DateTime now,
  required int sundayMinute,
  DateTime? sundayAskOn,
  bool monthEndOn = false,
  int monthEndMinute = 1080,
  int limit = 200,
  int extraReserved = 0,
}) {
  final sundays = planSundayReminders(
    items: items,
    cards: cards,
    checks: checks,
    now: now,
    minuteOfDay: sundayMinute,
    askOn: sundayAskOn,
  );
  final monthEnds = monthEndOn
      ? planMonthEndReminders(
          items: items,
          cards: cards,
          checks: checks,
          now: now,
          minuteOfDay: monthEndMinute,
        )
      : const <MonthEndReminder>[];
  final reserved = sundays.length + monthEnds.length + extraReserved;
  final itemLimit = (limit - reserved).clamp(0, limit);
  return (
    items: planReminders(items, now, limit: itemLimit),
    sundays: sundays,
    monthEnds: monthEnds,
  );
}

(String, String) monthEndReminderText(
  MonthEndReminder m, {
  required Currency currency,
  required bool hidePrices,
}) {
  final month = monthName(m.month);
  final title = '$month summary';
  if (hidePrices) {
    return (title, 'Your $month bill and expense summary is ready.');
  }
  final billsWord = m.billsCount == 1 ? '1 bill' : '${m.billsCount} bills';
  final cardsWord = m.cardsCount == 1 ? '1 card' : '${m.cardsCount} cards';
  final parts = <String>[];
  if (m.billsCount > 0 && m.cardsCount > 0) {
    parts.add(
      '${currency.format(m.dueMinor)} total: '
      '${currency.format(m.billsMinor)} in bills ($billsWord) and '
      '${currency.format(m.cardsMinor)} across $cardsWord.',
    );
  } else if (m.billsCount > 0) {
    parts.add('${currency.format(m.billsMinor)} in $billsWord this month.');
  } else {
    parts.add(
      '${currency.format(m.cardsMinor)} across $cardsWord this month.',
    );
  }
  if (m.cardsCount > 0 && m.differenceMinor > 0) {
    parts.add('${currency.format(m.differenceMinor)} over plan.');
  } else if (m.cardsCount > 0 && m.differenceMinor < 0) {
    parts.add('${currency.format(-m.differenceMinor)} under plan.');
  }
  return (title, parts.join(' '));
}

(String, String) sundayReminderText({
  required int count,
  required int dueMinor,
  required int month,
  required Currency currency,
  required bool hidePrices,
}) {
  const title = 'What’s on your cards?';
  final body = hidePrices
      ? '$count to check.'
      : '$count to check. ${currency.format(dueMinor)} due in '
            '${monthName(month)}.';
  return (title, body);
}
