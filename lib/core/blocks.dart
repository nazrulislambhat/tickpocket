/// The rules behind the coloured blocks: which colour each payment gets, how
/// they are laid out, and what is still to pay this month. Pure Dart.
library;

import 'billing.dart';
import 'cards.dart';
import 'standing.dart';
import 'things.dart';

/// Red isn't here on purpose: it only ever means "this needs you now".
enum BlockHue { orange, violet, yellow, teal, magenta, ink, blue, green }

const _usual = {
  'house-line': BlockHue.orange,
  'umbrella': BlockHue.green,
  'barbell': BlockHue.violet,
  'bold:wifi-high': BlockHue.blue,
  'lightning': BlockHue.yellow,
  'device-mobile': BlockHue.teal,
  'music-note': BlockHue.magenta,
  'car': BlockHue.ink,
};

/// The colour something starts with, going by its name alone. The same on
/// every device, which String.hashCode isn't.
BlockHue usualHue(String name) {
  final known = _usual[Things.instance.find(name)?.icon];
  if (known != null) return known;
  var h = 7;
  for (final c in name.trim().toLowerCase().codeUnits) {
    h = (h * 31 + c) & 0xFFFFFF;
  }
  return BlockHue.values[h % BlockHue.values.length];
}

/// Shares the colours out evenly. Each keeps its usual one unless that would
/// be used more than the others.
Map<String, BlockHue> _share(
  Iterable<(String, BlockHue)> wanted,
  List<BlockHue> hues,
) {
  final used = {for (final h in hues) h: 0};
  final out = <String, BlockHue>{};
  for (final (id, want) in wanted) {
    final least = used.values.reduce((a, b) => a < b ? a : b);
    final from = hues.indexOf(want);
    final start = from < 0 ? 0 : from;
    final hue = [
      for (var i = 0; i < hues.length; i++) hues[(start + i) % hues.length],
    ].firstWhere((h) => used[h] == least);
    used[hue] = used[hue]! + 1;
    out[id] = hue;
  }
  return out;
}

/// One colour for each payment, by id. Give it every payment, so that all
/// screens agree.
Map<String, BlockHue> paymentHues(Iterable<Subscription> items) {
  final sorted = [...items]..sort((a, b) => a.id.compareTo(b.id));
  return _share([
    for (final s in sorted) (s.id, usualHue(s.name)),
  ], BlockHue.values);
}

const _cardHues = [
  BlockHue.blue, BlockHue.green, BlockHue.violet, BlockHue.teal, //
  BlockHue.magenta, BlockHue.orange, BlockHue.ink,
];

/// One colour for each card, by id. A "Blue card" is blue.
Map<String, BlockHue> cardHues(Iterable<PayCard> cards) {
  final sorted = [...cards]..sort((a, b) => a.id.compareTo(b.id));
  BlockHue? named(PayCard c) {
    final words = c.name.toLowerCase().split(RegExp(r'\s+'));
    return _cardHues.where((h) => words.contains(h.name)).firstOrNull;
  }

  // The ones named after a colour choose first.
  sorted.sort(
    (a, b) => (named(a) == null ? 1 : 0) - (named(b) == null ? 1 : 0),
  );
  return _share([
    for (final c in sorted) (c.id, named(c) ?? BlockHue.blue),
  ], _cardHues);
}

/// How many blocks go in each row: bigger ones in twos, then threes. [most] is
/// lower when text is large.
List<int> blockRows(int slots, {int most = 3}) {
  if (slots <= 0) return const [];
  if (most <= 1) return List.filled(slots, 1);
  if (most == 2 || slots <= 4) {
    return [...List.filled(slots ~/ 2, 2), if (slots.isOdd) 1];
  }
  final twos = switch (slots % 3) {
    0 => 3,
    1 => 2,
    _ => 1,
  };
  return [...List.filled(twos, 2), ...List.filled((slots - twos * 2) ~/ 3, 3)];
}

/// A payment that still has to happen this month.
class ToPay {
  const ToPay(this.sub, this.date, this.count);
  final Subscription sub;

  /// The first one still to come.
  final DateTime date;
  final int count;

  int get minor => sub.amountMinor * count;
}

/// Whether to show it in red. Something new is asked about as soon as it is
/// added, but weeks ahead that isn't urgent.
bool needsYou(Standing x) => x.asks && (x.cancelling || x.days <= 7);

/// This month in blocks.
class MonthBlocks {
  MonthBlocks(List<Subscription> items, this.today)
    : board = Board(items, today) {
    final month = YearMonth.of(today);
    for (final s in items) {
      final next = s.nextOpen(today);
      final dates = s.occurrences(month.first, month.last).toList();
      final open = [
        for (final d in dates)
          if (next != null && !d.isBefore(next)) d,
      ];
      final gone = dates.length - open.length;
      if (gone > 0) paid.add(ToPay(s, dates.first, gone));
      // One put off since last month still has to be paid.
      if (next != null && next.isBefore(month.first)) open.insert(0, next);
      if (open.isNotEmpty) _open.add(ToPay(s, open.first, open.length));
    }
    paid.sort((a, b) => a.date.compareTo(b.date));
    toPayMinor = _open.fold(0, (sum, x) => sum + x.minor);
    paidMinor = paid.fold(0, (sum, x) => sum + x.minor);

    final soonest = [
      for (final x in board.live)
        if (_open.any((o) => o.sub.id == x.sub.id)) x,
    ].firstOrNull;
    first = board.asking.where(needsYou).firstOrNull ?? soonest;
    rest =
        [
          for (final x in _open)
            if (x.sub.id != first?.sub.id) x,
        ]..sort((a, b) {
          final byPrice = b.minor.compareTo(a.minor);
          return byPrice != 0 ? byPrice : a.date.compareTo(b.date);
        });
  }

  final DateTime today;
  final Board board;
  final _open = <ToPay>[];

  /// The one to answer now, or the next one to come.
  late final Standing? first;

  /// The others still to pay, the most expensive first.
  late final List<ToPay> rest;

  final paid = <ToPay>[];
  late final int toPayMinor;
  late final int paidMinor;

  /// Nothing to answer and nothing left this month.
  bool get allPaid => first == null;

  /// What comes after this month.
  Standing? get next => board.live.firstOrNull;
}
