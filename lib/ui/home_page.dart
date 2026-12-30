import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/billing.dart';
import '../core/blocks.dart';
import '../core/cards.dart';
import '../core/dates.dart';
import '../core/standing.dart';
import '../core/things.dart';
import '../data/store.dart';
import '../services/reminders.dart';
import 'blocks/block.dart';
import 'blocks/first_page.dart';
import 'blocks/keep_safe.dart';
import 'blocks/panel.dart';
import 'cards_page.dart' show cardLine;
import 'days/cancel_page.dart';
import 'days/check_page.dart' show openCardCheck;
import 'days/form_page.dart';
import 'days/one_page.dart';
import 'days/parts.dart';
import 'days/words.dart';
import 'icon_art.dart';
import 'theme.dart';
import 'top_nav.dart';

/// What is still to pay this month, as blocks: the next payment in red, then
/// the rest from the most to the least expensive.
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
    required this.onAdd,
    required this.onAddCard,
    required this.onOpenCards,
    required this.onEverything,
    this.onSettings,
    this.onSignIn,
  });

  final AppStore store;
  final Reminders reminders;
  final DateTime today;
  final VoidCallback onAdd;
  final VoidCallback onAddCard;
  final VoidCallback onOpenCards;
  final VoidCallback onEverything;

  /// Shown at the top on a phone. Computers have it in the navigation.
  final VoidCallback? onSettings;

  /// Given when nobody is signed in and signing in would keep the list safe.
  final VoidCallback? onSignIn;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  /// Picked on the first page, name by name.
  final _picked = <String>[];
  bool _adding = false;
  bool _busy = false;

  AppStore get _store => widget.store;
  DateTime get _tomorrow => widget.today.add(const Duration(days: 1));

  Future<void> _open(Subscription s) => openPanel<void>(
    context,
    OnePage(
      store: _store,
      reminders: widget.reminders,
      today: widget.today,
      id: s.id,
    ),
  );

  /// Saves an answer, says what happens next and offers to undo it.
  Future<void> _decide(
    Standing x,
    Decision d,
    String message, [
    DateTime? again,
  ]) async {
    final messenger = ScaffoldMessenger.of(context);
    final accessible = MediaQuery.accessibleNavigationOf(context);
    await _store.decide(x.sub.id, d, x.next, again);
    if (!mounted) return;
    showUndoSnack(
      messenger,
      message: message,
      accessible: accessible,
      onUndo: () => _store.save(x.sub),
    );
  }

  Future<void> _once(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } finally {
      _busy = false;
    }
  }

  Future<void> _yes(Standing x) => _once(() async {
    final name = x.sub.name;
    if (x.cancelling) return _gone(x);
    if (x.sub.ask == Ask.pay) {
      return _decide(x, Decision.paid, '$name is paid.');
    }
    return _decide(x, Decision.keep, 'Keeping $name.');
  });

  Future<void> _no(Standing x) => _once(() async {
    final name = x.sub.name;
    if (x.cancelling) {
      return _decide(
        x,
        Decision.cancelling,
        'We’ll ask about $name again tomorrow.',
        _tomorrow,
      );
    }
    if (x.sub.ask == Ask.pay) {
      return _decide(
        x,
        Decision.later,
        'We’ll ask about $name again tomorrow.',
        _tomorrow,
      );
    }
    await startCancelling(_store, x);
    if (!mounted) return;
    final gone = await openPanel<bool>(
      context,
      CancelPage(store: _store, item: x),
    );
    if (gone == true && mounted) await _gone(x);
  });

  Future<void> _gone(Standing x) {
    final s = x.sub;
    final saved = s.amountMinor == 0 || s.cycle == BillingCycle.once
        ? ''
        : ' ${_store.currency.format(s.yearMinor)} a year stays with you.';
    return _decide(x, Decision.cancelled, '${s.name} is cancelled.$saved');
  }

  /// Asks for a price and a date for each thing that was picked.
  Future<void> _addPicked() async {
    if (_adding || _picked.isEmpty) return;
    setState(() => _adding = true);
    final all = [..._picked];
    for (final (i, name) in all.indexed) {
      final saved = await openPanel<bool>(
        context,
        FormPage(
          store: _store,
          reminders: widget.reminders,
          today: widget.today,
          name: name,
          step: all.length > 1 ? '${i + 1} of ${all.length}' : null,
          next: i + 1 < all.length ? all[i + 1] : null,
        ),
      );
      if (!mounted) return;
      if (saved != true) break;
      _picked.remove(name);
    }
    setState(() => _adding = false);
    if (_store.items.isNotEmpty) await widget.reminders.askIfNeeded();
  }

  Future<void> _check(List<CardMonth> cards) async {
    final res = await openCardCheck(
      context,
      store: _store,
      reminders: widget.reminders,
      today: widget.today,
      cardIds: [for (final m in cards) m.card.id],
    );
    if (res == 'see_all') widget.onOpenCards();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _store,
    builder: (context, _) {
      final wide = isWide(context);
      final List<Widget> children;
      if (_adding ||
          (_store.complete && _store.items.isEmpty && _store.cards.isEmpty)) {
        children = [
          if (!wide) _phoneTop(),
          FirstPage(
            picked: _picked,
            onToggle: (name) => setState(
              () => _picked.contains(name)
                  ? _picked.remove(name)
                  : _picked.add(name),
            ),
            onSearch: widget.onAdd,
            onAdd: () => unawaited(_addPicked()),
            onSignIn: widget.onSignIn,
          ),
        ];
      } else if (_store.items.isEmpty && !_store.complete) {
        // The account's list is still on its way.
        children = [
          if (!wide) _phoneTop(),
          _Waiting(failed: _store.syncFailed, onRetry: _store.sync),
        ];
      } else {
        children = _month(context, wide);
      }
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
                  children: children,
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _phoneTop() => PhoneTop(
    title: monthName(widget.today.month),
    onSettings: widget.onSettings,
  );

  List<Widget> _month(BuildContext context, bool wide) {
    final store = _store, currency = store.currency;
    final m = MonthBlocks(store.items, widget.today);
    final hues = paymentHues(store.items);
    final plan = store.month(widget.today);
    final toCheck = store.sundayQuietOn(widget.today)
        ? const <CardMonth>[]
        : plan.toCheck;
    final month = monthName(widget.today.month);
    final gap = SizedBox(height: wide ? 12 : 8);

    return [
      if (!wide) _phoneTop(),
      if (store.syncFailed)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.cloud_off_outlined),
            label: const Text('Not synced. Try again'),
            onPressed: store.sync,
          ),
        ),
      if (!m.allPaid) ...[
        BigNumber(
          amount: currency.format(m.toPayMinor),
          words: wide ? 'still to pay in $month' : 'still to pay',
          size: wide ? (isRoomy(context) ? 100 : 84) : 58,
        ),
        SizedBox(height: wide ? 22 : 16),
      ],
      if (toCheck.isNotEmpty) ...[
        _CheckBlock(
          cards: toCheck,
          paint: context.hue(cardHues(store.cards)[toCheck.first.card.id]!),
          onStart: () => unawaited(_check(toCheck)),
          onLater: () => unawaited(store.putOffSunday(widget.today)),
        ),
        gap,
      ],
      if (wide)
        ..._wide(context, m, hues, plan)
      else ...[
        _first(context, m, hues, tall: false),
        gap,
        if (m.rest.isEmpty)
          _PaidLine(paid: m.paid.length, onTap: widget.onEverything)
        else
          BlockRows(
            most: _most(context),
            lead: 1.4,
            blocks: [
              for (final x in m.rest)
                (size) => _payment(context, x, hues, size: size),
              (size) => _paidTile(context, m, size),
            ],
          ),
      ],
      if (widget.onSignIn case final signIn?) ...[
        gap,
        KeepSafe(onSignIn: signIn),
      ],
    ];
  }

  int _most(BuildContext context) => switch (context.textGrowth) {
    > 1.45 => 1,
    > 1.15 => 2,
    _ => 3,
  };

  /// The next payment, or a big tick when nothing is left.
  Widget _first(
    BuildContext context,
    MonthBlocks m,
    Map<String, BlockHue> hues, {
    required bool tall,
  }) {
    final x = m.first;
    if (x == null) {
      return _AllPaid(
        month: m,
        total: _store.currency.format(m.paidMinor),
        tall: tall,
      );
    }
    return _NextBlock(
      item: x,
      price: x.sub.amountMinor == 0
          ? ''
          : '${_store.currency.format(x.sub.amountMinor)}. ',
      paint: needsYou(x) ? redPaint : context.hue(hues[x.sub.id]!),
      tall: tall,
      onOpen: () => unawaited(_open(x.sub)),
      onYes: () => unawaited(_yes(x)),
      onNo: () => unawaited(_no(x)),
    );
  }

  Widget _payment(
    BuildContext context,
    ToPay x,
    Map<String, BlockHue> hues, {
    required double size,
  }) {
    final s = x.sub;
    final day = ordinal(x.date.day);
    final price = x.minor == 0 ? '' : _store.currency.format(x.minor);
    final when = x.count > 1
        ? '${x.count} times'
        : x.date == widget.today
        ? 'today'
        : size >= 22
        ? 'on the $day'
        : day;
    final detail = price.isEmpty
        ? when
        : size >= 30 && x.count == 1
        ? '$price $when'
        : '$price, ${x.count == 1 && x.date != widget.today ? day : when}';
    return IconBlock(
      paint: context.hue(hues[s.id]!),
      art: IconArt.item(s),
      name: s.name,
      detail: detail,
      size: size,
      label:
          '${s.name}, ${price.isEmpty ? '' : '$price, '}'
          '${x.count > 1 ? '${x.count} payments, next on' : ''} '
          '${x.date.day} ${monthName(x.date.month)}',
      onTap: () => unawaited(_open(s)),
    );
  }

  /// On a phone: how many are paid, which also leads to the full list.
  Widget _paidTile(BuildContext context, MonthBlocks m, double size) {
    final n = m.paid.length;
    return IconBlock(
      paint: context.quietPaint,
      art: null,
      tick: n > 0,
      name: n > 0 ? '$n paid' : 'Everything',
      detail: '',
      size: size,
      label: n > 0 ? '$n paid. See everything' : 'See everything',
      onTap: widget.onEverything,
    );
  }

  List<Widget> _wide(
    BuildContext context,
    MonthBlocks m,
    Map<String, BlockHue> hues,
    MonthPlan plan,
  ) {
    const gap = 12.0;
    final roomy = isRoomy(context);
    final grow = context.textGrowth;
    // Fills the window when it can, so the page is seen in one go.
    final free = MediaQuery.sizeOf(context).height - 304;
    final height = free.clamp(540.0, 680.0) * grow;
    final quiet = MediaQuery.disableAnimationsOf(context);
    Widget tile(int i, double size) =>
        _payment(context, m.rest[i], hues, size: size);

    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 20,
          child: AnimatedSwitcher(
            duration: quiet ? Duration.zero : const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            layoutBuilder: (current, previous) => Stack(
              fit: StackFit.expand,
              children: [...previous, if (current != null) current],
            ),
            child: KeyedSubtree(
              key: ValueKey(m.first?.sub.id ?? 'all-paid'),
              child: _first(context, m, hues, tall: true),
            ),
          ),
        ),
        if (m.rest.length > 2) ...[
          const SizedBox(height: gap),
          Expanded(
            flex: 9,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: tile(2, 22)),
                if (m.rest.length > 3) ...[
                  const SizedBox(width: gap),
                  Expanded(child: tile(3, 22)),
                ],
              ],
            ),
          ),
        ],
      ],
    );
    final middle = m.rest.isEmpty
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 17, child: tile(0, 36)),
              if (m.rest.length > 1) ...[
                const SizedBox(height: gap),
                Expanded(flex: 10, child: tile(1, 26)),
              ],
            ],
          );
    final side = [
      for (final c in _sideCards(context, plan)) c,
      _PaidPanel(month: m, store: _store),
    ];
    final more = m.rest.length > 4 ? m.rest.sublist(4) : const <ToPay>[];
    final across = roomy ? 4 : 3;

    return [
      SandboxFrame(
        child: SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 5, child: left),
              if (middle != null) ...[
                const SizedBox(width: gap),
                Expanded(flex: 4, child: middle),
              ],
              if (roomy) ...[
                const SizedBox(width: gap),
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, w) in side.indexed) ...[
                        if (i > 0) const SizedBox(height: gap),
                        Expanded(child: w),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      for (var i = 0; i < more.length; i += across) ...[
        const SizedBox(height: gap),
        SizedBox(
          height: 148 * grow,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var k = i; k < math.min(i + across, more.length); k++) ...[
                if (k > i) const SizedBox(width: gap),
                Expanded(child: _payment(context, more[k], hues, size: 20)),
              ],
            ],
          ),
        ),
      ],
      if (!roomy) ...[
        const SizedBox(height: gap),
        SizedBox(
          height: 190 * grow,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, w) in side.indexed) ...[
                if (i > 0) const SizedBox(width: gap),
                Expanded(child: w),
              ],
            ],
          ),
        ),
      ],
    ];
  }

  /// Up to two cards beside the payments, or an offer to add the first.
  List<Widget> _sideCards(BuildContext context, MonthPlan plan) {
    final cards = [...plan.cards]
      ..sort((a, b) => b.amountMinor.compareTo(a.amountMinor));
    if (cards.isEmpty) {
      return [
        IconBlock(
          paint: context.hue(BlockHue.blue),
          art: ShapeArt.icon('credit-card'),
          name: 'Pay by credit card?',
          detail: 'Add it, check it on Sundays',
          size: 22,
          onTap: widget.onAddCard,
        ),
      ];
    }
    final hues = cardHues(_store.cards);
    final shown = cards.length > 2 ? 1 : cards.length;
    return [
      for (final cm in cards.take(shown))
        IconBlock(
          paint: context.hue(hues[cm.card.id]!),
          art: cardIcon(cm.card),
          name: cm.card.name,
          detail: cardLine(cm, _store.currency, widget.today),
          size: 22,
          onTap: widget.onOpenCards,
        ),
      if (cards.length > shown)
        IconBlock(
          paint: context.quietPaint,
          art: ShapeArt.icon('credit-card'),
          name: '${cards.length - shown} more cards',
          detail: '',
          size: 22,
          onTap: widget.onOpenCards,
        ),
    ];
  }
}

/// The page's name and the way to Settings, on a phone.
class PhoneTop extends StatelessWidget {
  const PhoneTop({super.key, required this.title, this.onSettings});
  final String title;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 2),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.6,
              color: context.colors.ink,
            ),
          ),
        ),
        if (onSettings != null)
          Transform.translate(
            offset: const Offset(8, 0),
            child: LineButton('Settings', onPressed: onSettings),
          ),
      ],
    ),
  );
}

/// The next payment, with its question when there is one.
class _NextBlock extends StatelessWidget {
  const _NextBlock({
    required this.item,
    required this.price,
    required this.paint,
    required this.tall,
    required this.onOpen,
    required this.onYes,
    required this.onNo,
  });

  final Standing item;
  final String price;
  final BlockPaint paint;

  /// Fills the height it is given, with bigger words.
  final bool tall;
  final VoidCallback onOpen, onYes, onNo;

  @override
  Widget build(BuildContext context) {
    final x = item, s = x.sub;
    final title = x.days < 0
        ? '${s.name} was due ${inDays(x.days)}'
        : '${s.name} ${inDays(x.days).replaceAll(' ', '\u00A0')}';
    final question = !needsYou(x)
        ? (x.kept ? 'You’re keeping it.' : 'Nothing to do yet.')
        : x.cancelling
        ? 'Did they confirm?'
        : s.ask == Ask.pay
        ? (x.days > 0 ? 'Paid it already?' : 'Have you paid it?')
        : 'Still using it?';
    final (no, yes) = x.cancelling
        ? ('Not yet', 'It’s cancelled')
        : s.ask == Ask.pay
        ? ('Later', 'Paid')
        : ('Cancel', 'Keep');

    return LayoutBuilder(
      builder: (context, box) {
        final roomy = tall && box.maxWidth > 440;
        final icon = roomy ? 140.0 : 88.0;
        final head = Row(
          children: [
            Transform.translate(
              offset: const Offset(-6, 0),
              child: ArtIcon(IconArt.item(s), size: icon, color: paint.on),
            ),
            SizedBox(width: roomy ? 12 : 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BlockText(title, size: roomy ? 36 : 27, lines: 3),
                  const SizedBox(height: 3),
                  BlockText(
                    '$price$question',
                    size: roomy ? 20 : 17,
                    weight: FontWeight.w500,
                    lines: 2,
                  ),
                ],
              ),
            ),
          ],
        );
        final buttons = !needsYou(x)
            ? null
            : ChoiceRow(
                children: [
                  MainButton(
                    no,
                    outline: paint.on,
                    height: 60,
                    size: 20,
                    radius: 20,
                    onPressed: onNo,
                  ),
                  MainButton(
                    yes,
                    fill: paint.on,
                    color: paint.fill,
                    height: 60,
                    size: 20,
                    radius: 20,
                    onPressed: onYes,
                  ),
                ],
              );
        return Block(
          paint: paint,
          radius: tall ? 32 : 30,
          padding: EdgeInsets.all(tall ? 24 : 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MergeSemantics(
                child: Semantics(
                  button: true,
                  hint: 'Opens the payment',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onOpen,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: head,
                    ),
                  ),
                ),
              ),
              if (tall) const Spacer(),
              if (buttons != null) ...[const SizedBox(height: 14), buttons],
            ],
          ),
        );
      },
    );
  }
}

class _AllPaid extends StatelessWidget {
  const _AllPaid({
    required this.month,
    required this.total,
    required this.tall,
  });
  final MonthBlocks month;
  final String total;
  final bool tall;

  @override
  Widget build(BuildContext context) {
    final next = month.next;
    final then = next == null
        ? ''
        : ' Next is ${next.sub.name}, on ${next.next!.day}\u00A0'
              '${monthName(next.next!.month)}.';
    // With nothing paid either, there was nothing to do this month.
    final none = month.paid.isEmpty;
    final words = [
      BlockText(none ? 'Nothing due.' : 'All paid.', size: 68, shrink: true),
      const SizedBox(height: 6),
      BlockText(
        month.paidMinor == 0
            ? '${none ? 'You’re clear until the end of the month' : 'This month is done'}.$then'
            : '$total this month.$then',
        size: 19,
        weight: FontWeight.w500,
        lines: 4,
      ),
    ];
    return Block(
      paint: greenPaint,
      radius: 32,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (tall)
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => Align(
                  alignment: Alignment.topLeft,
                  child: Tick(
                    size: math.min(box.maxHeight * 0.9, 240),
                    color: Colors.white,
                  ),
                ),
              ),
            )
          else
            const Align(
              alignment: Alignment.topLeft,
              child: Tick(size: 200, color: Colors.white),
            ),
          const SizedBox(height: 12),
          ...words,
        ],
      ),
    );
  }
}

/// The Sunday question, in the colour of the first card.
class _CheckBlock extends StatelessWidget {
  const _CheckBlock({
    required this.cards,
    required this.paint,
    required this.onStart,
    required this.onLater,
  });
  final List<CardMonth> cards;
  final BlockPaint paint;
  final VoidCallback onStart, onLater;

  @override
  Widget build(BuildContext context) {
    final n = cards.length;
    final words = Row(
      children: [
        ArtIcon(ShapeArt.icon('credit-card'), size: 64, color: paint.on),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BlockText(
                n == 1
                    ? '1 card to check this week'
                    : '$n cards to check this week',
                size: 25,
                lines: 3,
              ),
              const BlockText(
                'Type the full total on each one.',
                size: 17,
                weight: FontWeight.w500,
                lines: 2,
              ),
            ],
          ),
        ),
      ],
    );
    final buttons = ChoiceRow(
      children: [
        MainButton(
          'Later',
          outline: paint.on,
          height: 56,
          size: 19,
          radius: 20,
          onPressed: onLater,
        ),
        MainButton(
          'Start',
          fill: paint.on,
          color: paint.fill,
          height: 56,
          size: 19,
          radius: 20,
          onPressed: onStart,
        ),
      ],
    );
    return Block(
      paint: paint,
      radius: 30,
      child: isWide(context)
          ? Row(
              children: [
                Expanded(child: words),
                const SizedBox(width: 24),
                SizedBox(width: 300, child: buttons),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [words, const SizedBox(height: 14), buttons],
            ),
    );
  }
}

/// What is already paid, on a computer.
class _PaidPanel extends StatelessWidget {
  const _PaidPanel({required this.month, required this.store});
  final MonthBlocks month;
  final AppStore store;

  @override
  Widget build(BuildContext context) => Block(
    paint: context.quietPaint,
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
    child: LayoutBuilder(
      builder: (context, box) {
        final paid = month.paid.reversed.toList();
        final line = MediaQuery.textScalerOf(context).scale(17) * 1.75;
        final head = MediaQuery.textScalerOf(context).scale(22) * 1.5;
        final fits = math.max(0, ((box.maxHeight - head) / line).floor());
        // The last line says how many more there are.
        final shown = paid.length <= fits ? paid.length : math.max(0, fits - 1);
        Widget row(String a, String b) => SizedBox(
          height: line,
          child: Row(
            children: [
              Expanded(child: BlockText(a, size: 17, weight: FontWeight.w500)),
              const SizedBox(width: 12),
              BlockText(b, size: 17, weight: FontWeight.w500),
            ],
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: head,
              child: BlockText(
                paid.isEmpty ? 'Nothing paid yet' : 'Paid',
                size: 22,
              ),
            ),
            for (final x in paid.take(shown))
              row(
                x.sub.name,
                x.minor == 0 ? '' : store.currency.format(x.minor),
              ),
            if (paid.length > shown && fits > 0)
              row('And ${paid.length - shown} more', ''),
          ],
        );
      },
    ),
  );
}

/// Before an account's list has arrived for the first time.
class _Waiting extends StatelessWidget {
  const _Waiting({required this.failed, required this.onRetry});
  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          liveRegion: true,
          child: BlockText(
            failed ? 'We couldn’t get your list.' : 'Getting your list…',
            size: 34,
            lines: 3,
          ),
        ),
        if (failed) ...[
          const SizedBox(height: 16),
          SizedBox(
            width: 220,
            child: MainButton(
              'Try again',
              height: 60,
              size: 20,
              radius: 20,
              onPressed: onRetry,
            ),
          ),
        ],
      ],
    ),
  );
}

/// The way to the full list when there is nothing else to show.
class _PaidLine extends StatelessWidget {
  const _PaidLine({required this.paid, required this.onTap});
  final int paid;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Block(
    paint: context.quietPaint,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
    label: paid > 0 ? '$paid paid. See everything' : 'See everything',
    onTap: onTap,
    child: Row(
      children: [
        Expanded(
          child: BlockText(paid > 0 ? '$paid paid' : 'Everything', size: 20),
        ),
        Icon(Icons.chevron_right, size: 28, color: context.colors.ink),
      ],
    ),
  );
}
