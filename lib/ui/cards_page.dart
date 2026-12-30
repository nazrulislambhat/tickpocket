import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/billing.dart';
import '../core/blocks.dart';
import '../core/cards.dart';
import '../core/dates.dart';
import '../core/money.dart';
import '../data/store.dart';
import '../services/reminders.dart';
import 'blocks/block.dart';
import 'blocks/panel.dart';
import 'days/card_add_expense_page.dart';
import 'days/card_expense_page.dart';
import 'days/card_form_page.dart';
import 'days/card_page.dart' show cardPlanStatus, cardStatementLine;
import 'days/check_page.dart';
import 'days/parts.dart';
import 'home_page.dart' show PhoneTop;
import 'icon_art.dart';
import 'theme.dart';
import 'top_nav.dart' show isRoomy, isWide, pageWidth;

/// One line about a card for its block: its total, or when it is checked next.
String cardLine(CardMonth cm, Currency currency, DateTime today) {
  if (cm.last == null) {
    if (!cm.card.askSunday) return currency.format(cm.amountMinor);
    final days = nextSunday(today).difference(today).inDays;
    return days == 1 ? 'Check it tomorrow' : 'Check it on Sunday';
  }
  final total = currency.format(cm.amountMinor);
  return cm.warns ? '$total, ${currency.format(cm.overMinor)} over' : total;
}

/// The first Sunday after [today].
DateTime nextSunday(DateTime today) =>
    sundayOf(today).add(const Duration(days: 7));

/// Every card as a block in its own colour. A computer shows the chosen one in
/// full beside the others.
class CardsPage extends StatefulWidget {
  const CardsPage({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
    required this.onAddCard,
    this.onSettings,
  });

  final AppStore store;
  final Reminders reminders;
  final DateTime today;
  final VoidCallback onAddCard;

  /// Shown at the top on a phone.
  final VoidCallback? onSettings;

  @override
  State<CardsPage> createState() => _CardsPageState();
}

class _CardsPageState extends State<CardsPage> {
  String? _selectedId;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      final wide = isWide(context);
      final store = widget.store, currency = store.currency;
      final cards = [...store.month(widget.today).cards]
        ..sort((a, b) {
          final byAmount = b.amountMinor.compareTo(a.amountMinor);
          return byAmount != 0
              ? byAmount
              : a.card.name.toLowerCase().compareTo(b.card.name.toLowerCase());
        });
      final total = cards.fold(0, (sum, x) => sum + x.amountMinor);
      final n = cards.length;
      final month = monthName(widget.today.month);
      return Scaffold(
        body: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            primary: false,
            padding: wide
                ? const EdgeInsets.fromLTRB(40, 20, 40, 48)
                : const EdgeInsets.fromLTRB(16, 8, 16, 20),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: wide ? pageWidth - 80 : daysWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!wide)
                      PhoneTop(title: 'Cards', onSettings: widget.onSettings),
                    if (n > 0) ...[
                      BigNumber(
                        amount: currency.format(total),
                        words:
                            'on $n ${n == 1 ? 'card' : 'cards'}'
                            '${wide ? ' in $month' : ''}',
                        size: wide ? (isRoomy(context) ? 100 : 84) : 58,
                      ),
                      SizedBox(height: wide ? 22 : 16),
                    ],
                    if (n == 0)
                      _NoCards(onAdd: widget.onAddCard)
                    else if (wide)
                      ..._wide(context, cards)
                    else
                      ..._phone(context, cards),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  List<Widget> _phone(BuildContext context, List<CardMonth> cards) {
    final hues = cardHues(widget.store.cards);
    return [
      for (final (i, cm) in cards.indexed) ...[
        if (i > 0) const SizedBox(height: 8),
        _CardBlock(
          cm: cm,
          store: widget.store,
          today: widget.today,
          paint: context.hue(hues[cm.card.id]!),
          onTap: () => unawaited(
            Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) => CardBlocksPage(
                  store: widget.store,
                  reminders: widget.reminders,
                  today: widget.today,
                  id: cm.card.id,
                ),
              ),
            ),
          ),
        ),
      ],
      const SizedBox(height: 8),
      SizedBox(
        height: 76 * context.textGrowth,
        child: _AddCardBlock(onTap: widget.onAddCard),
      ),
    ];
  }

  List<Widget> _wide(BuildContext context, List<CardMonth> cards) {
    const gap = 12.0;
    final roomy = isRoomy(context);
    final grow = context.textGrowth;
    final hues = cardHues(widget.store.cards);
    final cm =
        cards.where((x) => x.card.id == _selectedId).firstOrNull ?? cards.first;
    final others = [
      for (final x in cards)
        if (x.card.id != cm.card.id) x,
    ];
    final actions = CardActions(
      store: widget.store,
      reminders: widget.reminders,
      today: widget.today,
    );
    final free = MediaQuery.sizeOf(context).height - 276;
    final height = free.clamp(600.0, 700.0) * grow;
    final head = CardHead(
      cm: cm,
      store: widget.store,
      today: widget.today,
      paint: context.hue(hues[cm.card.id]!),
      actions: actions,
      fills: true,
    );
    final on = CardExpenses(
      cm: cm,
      store: widget.store,
      today: widget.today,
      actions: actions,
      most: grow > 1.3 ? 1 : 2,
      gap: gap,
      height: height,
    );
    Widget other(CardMonth x) => _CardBlock(
      cm: x,
      store: widget.store,
      today: widget.today,
      paint: context.hue(hues[x.card.id]!),
      small: true,
      onTap: () => setState(() => _selectedId = x.card.id),
    );
    final next = _NextCheck(today: widget.today, cards: cards);
    final side = [for (final x in others) other(x), next];

    return [
      SandboxFrame(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 5,
              child: SizedBox(height: height, child: head),
            ),
            const SizedBox(width: gap),
            Expanded(flex: 4, child: on),
            if (roomy) ...[
              const SizedBox(width: gap),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, w) in side.indexed) ...[
                      if (i > 0) const SizedBox(height: gap),
                      SizedBox(
                        // They share the height while they can stay readable.
                        height: math.max(
                          172 * grow,
                          (height - gap * (side.length - 1)) / side.length,
                        ),
                        child: w,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      if (!roomy)
        for (var i = 0; i < side.length; i += 3) ...[
          const SizedBox(height: gap),
          SizedBox(
            height: 180 * grow,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var k = i; k < math.min(i + 3, side.length); k++) ...[
                  if (k > i) const SizedBox(width: gap),
                  Expanded(child: side[k]),
                ],
              ],
            ),
          ),
        ],
    ];
  }
}

/// What can be done with a card. Each page opens in a panel on a computer.
class CardActions {
  const CardActions({
    required this.store,
    required this.reminders,
    required this.today,
  });
  final AppStore store;
  final Reminders reminders;
  final DateTime today;

  /// Says whether the card was deleted.
  Future<bool> edit(BuildContext context, PayCard card) async {
    final res = await openPanel<Object?>(
      context,
      CardFormPage(
        store: store,
        reminders: reminders,
        today: today,
        existing: card,
      ),
    );
    return res is DeletedCard;
  }

  Future<void> addExpense(BuildContext context, PayCard card) =>
      openPanel<Object?>(
        context,
        CardAddExpensePage(
          store: store,
          reminders: reminders,
          today: today,
          card: card,
        ),
      );

  Future<void> expense(BuildContext context, PayCard card, Subscription s) =>
      openPanel<Object?>(
        context,
        CardExpensePage(
          store: store,
          reminders: reminders,
          today: today,
          cardId: card.id,
          itemId: s.id,
        ),
      );

  Future<void> total(BuildContext context, PayCard card) => openCardCheck(
    context,
    store: store,
    reminders: reminders,
    today: today,
    cardIds: [card.id],
    singleCard: true,
  );
}

/// One card on a phone.
class CardBlocksPage extends StatelessWidget {
  const CardBlocksPage({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
    required this.id,
  });
  final AppStore store;
  final Reminders reminders;
  final DateTime today;
  final String id;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final cm = store.month(today).of(id);
      if (cm == null) return const DaysPage(children: []);
      final actions = CardActions(
        store: store,
        reminders: reminders,
        today: today,
      );
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: daysWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                      children: [
                        CardHead(
                          cm: cm,
                          store: store,
                          today: today,
                          paint: context.hue(cardHues(store.cards)[id]!),
                          actions: actions,
                          onBack: () => Navigator.maybePop(context),
                        ),
                        const Padding(
                          padding: EdgeInsets.fromLTRB(4, 18, 4, 10),
                          child: Text(
                            'What’s on it',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.6,
                            ),
                          ),
                        ),
                        CardExpenses(
                          cm: cm,
                          store: store,
                          today: today,
                          actions: actions,
                          most: switch (context.textGrowth) {
                            > 1.45 => 1,
                            > 1.15 => 2,
                            _ => 3,
                          },
                          gap: 8,
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    child: ChoiceRow(
                      children: [
                        MainButton(
                          'Add an expense',
                          outline: context.colors.ink,
                          height: 60,
                          size: 18,
                          radius: 22,
                          onPressed: () =>
                              unawaited(actions.addExpense(context, cm.card)),
                        ),
                        MainButton(
                          'Change the total',
                          fill: context.colors.button,
                          color: context.colors.onButton,
                          height: 60,
                          size: 18,
                          radius: 22,
                          onPressed: () =>
                              unawaited(actions.total(context, cm.card)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// The card itself: its name, its total and how that compares.
class CardHead extends StatelessWidget {
  const CardHead({
    super.key,
    required this.cm,
    required this.store,
    required this.today,
    required this.paint,
    required this.actions,
    this.onBack,
    this.fills = false,
  });
  final CardMonth cm;
  final AppStore store;
  final DateTime today;
  final BlockPaint paint;
  final CardActions actions;
  final VoidCallback? onBack;

  /// Fills its height, with the Sundays and the buttons inside.
  final bool fills;

  @override
  Widget build(BuildContext context) {
    final card = cm.card, currency = store.currency, on = paint.on;
    final edit = LineButton(
      'Edit',
      color: on,
      onPressed: () async {
        final navigator = Navigator.of(context);
        final gone = await actions.edit(context, card);
        if (gone && onBack != null) navigator.pop();
      },
    );
    final name = Row(
      children: [
        ArtIcon(cardIcon(card), size: fills ? 66 : 54, color: on),
        const SizedBox(width: 12),
        Expanded(
          child: Semantics(
            header: true,
            child: BlockText(card.name, size: fills ? 32 : 27, lines: 2),
          ),
        ),
        if (fills) edit,
      ],
    );
    final amount = Semantics(
      label: currency.format(cm.amountMinor),
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          currency.format(cm.amountMinor),
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: fills ? 96 : 82,
            height: 1.05,
            fontWeight: FontWeight.w600,
            letterSpacing: fills ? -6.2 : -5.3,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
    final words = [
      BlockText(
        cardPlanStatus(cm, currency),
        size: fills ? 20 : 17,
        weight: FontWeight.w500,
        lines: 3,
      ),
      if (cardStatementLine(cm) case final line?) ...[
        const SizedBox(height: 4),
        BlockText(
          line,
          size: fills ? 16 : 15,
          weight: FontWeight.w500,
          lines: 2,
        ),
        if (cm.statement case final w?) ...[
          const SizedBox(height: 10),
          AnimatedCycleBar(
            value:
                (today.difference(w.start).inDays + 1) /
                math.max(1, w.close.difference(w.start).inDays + 1),
            color: on,
          ),
        ],
      ],
      if (cm.firstMonth) ...[
        const SizedBox(height: 4),
        const BlockText(
          'The plan may be low this month, because the card is new.',
          size: 16,
          weight: FontWeight.w500,
          lines: 3,
        ),
      ],
    ];
    if (!fills) {
      return Block(
        paint: paint,
        radius: 34,
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Transform.translate(
                  offset: const Offset(-8, 0),
                  child: LineButton('Back', color: on, onPressed: onBack),
                ),
                Transform.translate(offset: const Offset(8, 0), child: edit),
              ],
            ),
            name,
            amount,
            ...words,
          ],
        ),
      );
    }
    return Block(
      paint: paint,
      radius: 34,
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          name,
          const Spacer(),
          amount,
          const SizedBox(height: 4),
          ...words,
          const SizedBox(height: 18),
          // The bars take what is left and disappear before anything is cut.
          Expanded(
            flex: 6,
            child: SundayBars(checks: cm.checks, currency: currency, on: on),
          ),
          const SizedBox(height: 18),
          ChoiceRow(
            children: [
              MainButton(
                'Add an expense',
                outline: on,
                height: 60,
                size: 19,
                radius: 20,
                onPressed: () => unawaited(actions.addExpense(context, card)),
              ),
              MainButton(
                'Change the total',
                fill: on,
                color: paint.fill,
                height: 60,
                size: 19,
                radius: 20,
                onPressed: () => unawaited(actions.total(context, card)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// This month's totals as bars, oldest first.
class SundayBars extends StatelessWidget {
  const SundayBars({
    super.key,
    required this.checks,
    required this.currency,
    required this.on,
  });
  final List<CardCheck> checks;
  final Currency currency;
  final Color on;

  @override
  Widget build(BuildContext context) {
    // Five Sundays at most; someone who checks every day sees the last ones.
    final shown = checks.length > 5
        ? checks.sublist(checks.length - 5)
        : checks;
    if (shown.isEmpty) return const SizedBox();
    final peak = math.max(
      1,
      shown.fold(0, (m, x) => math.max(m, x.amountMinor)),
    );
    return LayoutBuilder(
      builder: (context, box) {
        final words = MediaQuery.textScalerOf(context).scale(18) * 1.4;
        final room = math.min(box.maxHeight - words * 2 - 14, 170.0);
        if (room < 24) return const SizedBox();
        return Align(
          alignment: Alignment.bottomLeft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, x) in shown.indexed) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    label:
                        '${currency.format(x.amountMinor)} on ${x.day.day} '
                        '${monthName(x.day.month)}',
                    excludeSemantics: true,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: words,
                          child: BlockText(
                            currency.format(x.amountMinor),
                            size: 18,
                            shrink: true,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          height: math.max(8, room * x.amountMinor / peak),
                          decoration: BoxDecoration(
                            color: on,
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        const SizedBox(height: 6),
                        SizedBox(
                          height: words,
                          child: BlockText(
                            '${x.day.day} ${shortMonth(x.day.month)}',
                            size: 15,
                            weight: FontWeight.w500,
                            shrink: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              // One bar shouldn't be as wide as the card.
              for (var i = shown.length; i < 4; i++) ...[
                const SizedBox(width: 12),
                const Spacer(),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// What is on a card, as blocks that add up to its total: the planned
/// payments, and in red whatever wasn't planned.
class CardExpenses extends StatelessWidget {
  const CardExpenses({
    super.key,
    required this.cm,
    required this.store,
    required this.today,
    required this.actions,
    required this.most,
    required this.gap,
    this.height,
  });
  final CardMonth cm;
  final AppStore store;
  final DateTime today;
  final CardActions actions;
  final int most;
  final double gap;

  /// Shares this height between the rows, unless they would get too small.
  final double? height;

  @override
  Widget build(BuildContext context) {
    final currency = store.currency;
    final hues = paymentHues(store.items);
    final minor = <String, int>{};
    for (final p in cm.payments) {
      minor[p.sub.id] = (minor[p.sub.id] ?? 0) + p.sub.amountMinor;
    }
    final due = [
      for (final s in cm.items)
        if (minor.containsKey(s.id)) (minor[s.id]!, s),
    ];
    final entries = <(int, Subscription?)>[
      ...due,
      if (cm.last != null && cm.hasPlan && cm.overMinor > 0)
        (cm.overMinor, null),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    final later = [
      for (final s in cm.items)
        if (!minor.containsKey(s.id)) s,
    ];

    if (cm.items.isEmpty && entries.isEmpty) {
      return Block(
        paint: context.quietPaint,
        padding: const EdgeInsets.all(22),
        child: const BlockText(
          'No expenses on this card yet.',
          size: 19,
          weight: FontWeight.w500,
          lines: 4,
        ),
      );
    }

    final blocks = <Widget Function(double)>[
      for (final (amount, s) in entries)
        (size) => s == null
            ? IconBlock(
                // In its first month the plan is often too low, so no alarm.
                paint: cm.firstMonth ? context.quietPaint : redPaint,
                art: ShapeArt.icon('receipt'),
                name: 'Not planned',
                detail: currency.format(amount),
                size: size,
                onTap: () => unawaited(actions.addExpense(context, cm.card)),
              )
            : IconBlock(
                paint: context.hue(hues[s.id]!),
                art: IconArt.item(s),
                name: s.name,
                detail: amount == 0 ? '' : currency.format(amount),
                size: size,
                onTap: () => unawaited(actions.expense(context, cm.card, s)),
              ),
      for (final s in later)
        (size) => IconBlock(
          paint: context.quietPaint,
          art: IconArt.item(s),
          name: s.name,
          detail: switch (s.nextOpen(today)) {
            final d? => 'Next ${d.day} ${shortMonth(d.month)}',
            null => 'Finished',
          },
          size: size,
          onTap: () => unawaited(actions.expense(context, cm.card, s)),
        ),
    ];
    final full = height;
    if (full == null) {
      return BlockRows(most: most, lead: 1.2, gap: gap, blocks: blocks);
    }
    // The dearest get a row each once two to a row would be too few.
    final n = blocks.length;
    final rows = most == 1
        ? List.filled(n, 1)
        : [...List.filled(n ~/ 2, 2), if (n.isOdd) 1];
    final least = 132 * context.textGrowth;
    final each = math.max(
      least,
      (full - gap * (rows.length - 1)) / math.max(rows.length, 2),
    );
    var i = 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (r, count) in rows.indexed) ...[
          if (r > 0) SizedBox(height: gap),
          SizedBox(
            height: each,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var k = 0; k < count; k++) ...[
                  if (k > 0) SizedBox(width: gap),
                  Expanded(child: blocks[i++](each > 180 ? 25 : 20)),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _CardBlock extends StatelessWidget {
  const _CardBlock({
    required this.cm,
    required this.store,
    required this.today,
    required this.paint,
    required this.onTap,
    this.small = false,
  });
  final CardMonth cm;
  final AppStore store;
  final DateTime today;
  final BlockPaint paint;
  final VoidCallback onTap;

  /// Fills the height it is given, beside the chosen card.
  final bool small;

  @override
  Widget build(BuildContext context) {
    final currency = store.currency;
    final amount = currency.format(cm.amountMinor);
    final line = cm.last == null && cm.card.askSunday
        ? cardLine(cm, currency, today)
        : !cm.hasPlan
        ? (cm.amountMinor == 0 ? 'Nothing on it' : 'No plan this month')
        : cm.differenceMinor > 0
        ? '${currency.format(cm.overMinor)} more than you planned'
        : cm.differenceMinor < 0
        ? '${currency.format(-cm.differenceMinor)} less than you planned'
        : 'Just as planned';
    final name = Row(
      children: [
        ArtIcon(cardIcon(cm.card), size: small ? 46 : 52, color: paint.on),
        const SizedBox(width: 10),
        Expanded(
          child: BlockText(cm.card.name, size: small ? 22 : 25, lines: 2),
        ),
      ],
    );
    return Block(
      paint: paint,
      radius: 32,
      padding: EdgeInsets.all(small ? 18 : 20),
      label: '${cm.card.name}, $amount, $line',
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          name,
          if (small) const Spacer() else const SizedBox(height: 40),
          BlockText(amount, size: small ? 40 : 58, shrink: true),
          const SizedBox(height: 2),
          BlockText(
            line,
            size: small ? 16 : 17,
            weight: FontWeight.w500,
            shrink: small,
            lines: 2,
          ),
        ],
      ),
    );
  }
}

class _AddCardBlock extends StatelessWidget {
  const _AddCardBlock({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Block(
    paint: context.quietPaint,
    padding: const EdgeInsets.symmetric(horizontal: 20),
    label: 'Add a card',
    onTap: onTap,
    child: Row(
      children: [
        const Expanded(child: BlockText('Add a card', size: 20)),
        Icon(Icons.add, size: 30, color: context.colors.ink),
      ],
    ),
  );
}

/// When the cards are asked about next.
class _NextCheck extends StatelessWidget {
  const _NextCheck({required this.today, required this.cards});
  final DateTime today;
  final List<CardMonth> cards;

  @override
  Widget build(BuildContext context) {
    final asks = cards.any((x) => x.card.askSunday);
    final next = nextSunday(today);
    return Block(
      paint: context.quietPaint,
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const BlockText('Next check', size: 23),
          const SizedBox(height: 4),
          BlockText(
            asks
                ? 'Sunday ${next.day} ${monthName(next.month)}. The Android '
                      'app reminds you.'
                : 'None of your cards ask on Sundays.',
            size: 16,
            weight: FontWeight.w500,
            lines: 3,
          ),
        ],
      ),
    );
  }
}

/// Before the first card: what adding one is for.
class _NoCards extends StatelessWidget {
  const _NoCards({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final paint = context.hue(BlockHue.blue);
    final wide = isWide(context);
    return Padding(
      padding: EdgeInsets.only(top: wide ? 16 : 8),
      child: Block(
        paint: paint,
        radius: 34,
        padding: EdgeInsets.all(wide ? 40 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Transform.translate(
              offset: const Offset(-14, 0),
              child: ArtIcon(
                ShapeArt.icon('credit-card'),
                size: wide ? 240 : 210,
                color: paint.on,
              ),
            ),
            BlockText(
              'Do you pay any of these by credit card?',
              size: wide ? 56 : 38,
              lines: 6,
            ),
            const SizedBox(height: 10),
            const BlockText(
              'Then once a week we ask what’s on it, so the bill is no '
              'surprise. Never a card number, only the name.',
              size: 19,
              weight: FontWeight.w500,
              lines: 8,
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: wide ? 320 : double.infinity,
              child: MainButton(
                'Add a card',
                fill: paint.on,
                color: paint.fill,
                height: 64,
                size: 21,
                radius: 22,
                onPressed: onAdd,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
