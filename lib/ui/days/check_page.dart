import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/cards.dart';
import '../../core/dates.dart';
import '../../data/store.dart';
import '../../services/reminders.dart';
import '../icon_art.dart';
import '../theme.dart';
import '../top_nav.dart' show isWide;
import 'card_page.dart';
import 'number_pad.dart';
import 'parts.dart';

const _red = Color(0xFFC5161D);
const _ink = Color(0xFF17181C);

/// Opens the card check in a floating panel on wide windows and full-screen on
/// narrow ones, preserving check state across resizes.
Future<Object?> openCardCheck(
  BuildContext context, {
  required AppStore store,
  required Reminders reminders,
  required DateTime today,
  required List<String> cardIds,
  bool singleCard = false,
}) {
  final page = CheckPage(
    store: store,
    reminders: reminders,
    today: today,
    cardIds: cardIds,
    singleCard: singleCard,
    inDialog: true,
  );
  return showDialog<Object?>(
    context: context,
    barrierDismissible: false,
    builder: (context) {
      final wide = isWide(context);
      return Dialog(
        clipBehavior: Clip.antiAlias,
        insetPadding: wide ? const EdgeInsets.all(24) : EdgeInsets.zero,
        child: ConstrainedBox(
          constraints: wide
              ? const BoxConstraints(maxWidth: 500, maxHeight: 740)
              : const BoxConstraints(),
          child: page,
        ),
      );
    },
  );
}

/// Steps through [cardIds], saving each card's full total for [today].
class CheckPage extends StatefulWidget {
  const CheckPage({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
    required this.cardIds,
    this.singleCard = false,
    this.inDialog = false,
  });

  final AppStore store;
  final Reminders reminders;
  final DateTime today;
  final List<String> cardIds;
  final bool singleCard;
  final bool inDialog;

  @override
  State<CheckPage> createState() => _CheckPageState();
}

class _CheckPageState extends State<CheckPage> {
  int _index = 0;
  final _amount = PadAmount();
  final _entered = <String, int>{};
  final _focus = FocusNode();
  Timer? _blink;
  bool _cursorOn = true;
  bool _busy = false;
  bool _done = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still) {
      _blink?.cancel();
      _blink = null;
      _cursorOn = true;
    } else {
      _blink ??= Timer.periodic(const Duration(milliseconds: 530), (_) {
        if (mounted) setState(() => _cursorOn = !_cursorOn);
      });
    }
  }

  @override
  void dispose() {
    _blink?.cancel();
    _focus.dispose();
    super.dispose();
  }

  void _back() {
    if (_index <= 0 || _busy) return;
    setState(() {
      _index--;
      final prevId = widget.cardIds[_index];
      final prev = _entered[prevId];
      if (prev != null) {
        _amount.setMinor(prev);
      } else {
        _amount.raw = '';
      }
    });
  }

  Future<void> _save(CardMonth cm, int minor) async {
    if (_busy) return;
    _busy = true;
    final navigator = Navigator.of(context);
    final id = cm.card.id;
    _entered[id] = minor;
    await widget.store.check(id, widget.today, minor);
    if (!mounted) return;
    final after = widget.store.month(widget.today).of(id);
    if (after != null && after.warns) {
      await navigator.push<void>(
        cut<void>(
          OverPlanPage(
            store: widget.store,
            reminders: widget.reminders,
            today: widget.today,
            cardMonth: after,
          ),
        ),
      );
      if (!mounted) return;
    }
    if (_index + 1 < widget.cardIds.length) {
      setState(() {
        _index++;
        final nextId = widget.cardIds[_index];
        final prev = _entered[nextId];
        if (prev != null) {
          _amount.setMinor(prev);
        } else {
          _amount.raw = '';
        }
        _busy = false;
      });
      return;
    }
    if (widget.singleCard) {
      navigator.pop(true);
      return;
    }
    if (widget.inDialog) {
      setState(() {
        _done = true;
        _busy = false;
      });
      return;
    }
    await navigator.pushReplacement<Object?, Object?>(
      cut<Object?>(
        AllCheckedPage(store: widget.store, today: widget.today),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _done
      ? AllCheckedPage(store: widget.store, today: widget.today)
      : ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      if (_index >= widget.cardIds.length) {
        return const DaysPage(children: []);
      }
      final plan = widget.store.month(widget.today);
      final cm = plan.of(widget.cardIds[_index]);
      if (cm == null) return const DaysPage(children: []);
      final c = context.colors;
      final currency = widget.store.currency;
      final card = cm.card;
      final earlier = cm.checks
          .where((x) => x.day.isBefore(widget.today))
          .lastOrNull;

      final String leftLabel;
      final int leftAmount;
      final String? note;
      if (cm.hasPlan) {
        leftLabel = 'As planned';
        leftAmount = cm.plannedSoFarMinor;
        note =
            'You planned ${currency.format(cm.plannedMinor)} this month. '
            '${currency.format(cm.plannedSoFarMinor)} of it should be on it '
            'by now.';
      } else if (earlier != null) {
        leftLabel = 'No change';
        leftAmount = earlier.amountMinor;
        note = 'Last time it was ${currency.format(earlier.amountMinor)}.';
      } else {
        leftLabel = 'Nothing on it';
        leftAmount = 0;
        note = null;
      }

      final display = _amount.isEmpty ? '0' : _amount.formatted(currency);
      final semanticAmount =
          '${currency.symbol}${_amount.isEmpty ? '0' : display}';

      final amountBox = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: semanticAmount,
            liveRegion: true,
            excludeSemantics: true,
            child: MediaQuery.withNoTextScaling(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      currency.symbol,
                      style: PriceField.style(c.ink),
                    ),
                    const SizedBox(width: 2),
                    Text(
                      display,
                      style: PriceField.style(
                        _amount.isEmpty ? c.faint : c.ink,
                      ),
                    ),
                    const SizedBox(width: 3),
                    Opacity(
                      opacity: _cursorOn ? 1 : 0,
                      child: Container(
                        width: 3,
                        height: 48,
                        color: c.accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Container(height: 3, color: c.ink),
        ],
      );

      final header = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ArtIcon(IconArt.card(card), size: 48, color: c.ink),
              const SizedBox(width: 12),
              Expanded(
                child: BigTitle(
                  'What’s on ${card.name}?',
                  size: card.name.length > 16 ? 28 : 36,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'The card’s full total, not just this week.',
            style: TextStyle(fontSize: 16, height: 1.35, color: c.muted),
          ),
          const SizedBox(height: 18),
          amountBox,
          if (note != null) ...[
            const SizedBox(height: 14),
            Text(
              note,
              style: TextStyle(fontSize: 15, height: 1.4, color: c.muted),
            ),
          ],
          if (cm.hasPlan && earlier != null)
            Align(
              alignment: Alignment.centerLeft,
              child: LineButton(
                'Last time: ${currency.format(earlier.amountMinor)}',
                onPressed: () =>
                    setState(() => _amount.setMinor(earlier.amountMinor)),
              ),
            ),
        ],
      );

      return PopScope(
        canPop: _index == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _index > 0) _back();
        },
        child: Focus(
          focusNode: _focus,
          autofocus: true,
          onKeyEvent: (_, event) => NumberPad.handleKey(
            event,
            amount: _amount,
            onChanged: () => setState(() {}),
            onSubmit: () {
              final minor = _amount.minor;
              if (minor != null) unawaited(_save(cm, minor));
            },
          ),
          child: DaysFrame(
            onBack: _index > 0 ? _back : () => Navigator.pop(context),
            trailing: widget.cardIds.length > 1
                ? Text(
                    '${_index + 1} of ${widget.cardIds.length}',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w500,
                    ),
                  )
                : null,
            bottom: [
              ChoiceRow(
                children: [
                  MainButton(
                    leftLabel,
                    outline: c.ink,
                    height: 64,
                    size: 20,
                    onPressed: _busy
                        ? null
                        : () => unawaited(_save(cm, leftAmount)),
                  ),
                  MainButton(
                    'Next',
                    height: 64,
                    size: 20,
                    onPressed: _amount.isEmpty || _busy
                        ? null
                        : () => unawaited(_save(cm, _amount.minor!)),
                  ),
                ],
              ),
            ],
            body: LayoutBuilder(
              builder: (context, box) {
                final sideways = box.maxWidth > box.maxHeight * 1.15;
                if (sideways) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(24, 6, 24, 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: SingleChildScrollView(child: header),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: SingleChildScrollView(
                            child: NumberPad(
                              currency: currency,
                              amount: _amount,
                              keyHeight: 48,
                              onChanged: () => setState(() {}),
                              onSubmit: () {
                                final minor = _amount.minor;
                                if (minor != null) unawaited(_save(cm, minor));
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }
                final keyHeight = (box.maxHeight * 0.115).clamp(48.0, 58.0);
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      header,
                      const SizedBox(height: 18),
                      NumberPad(
                        currency: currency,
                        amount: _amount,
                        keyHeight: keyHeight,
                        onChanged: () => setState(() {}),
                        onSubmit: () {
                          final minor = _amount.minor;
                          if (minor != null) unawaited(_save(cm, minor));
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );
    },
  );
}

/// Red warning shown after saving a card total that exceeds the monthly plan.
class OverPlanPage extends StatelessWidget {
  const OverPlanPage({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
    required this.cardMonth,
  });

  final AppStore store;
  final Reminders reminders;
  final DateTime today;
  final CardMonth cardMonth;

  Future<void> _why(BuildContext context) async {
    final navigator = Navigator.of(context);
    await navigator.push<void>(
      MaterialPageRoute(
        builder: (_) => CardPage(
          store: store,
          reminders: reminders,
          today: today,
          id: cardMonth.card.id,
        ),
      ),
    );
    if (context.mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final currency = store.currency;
    final over = currency.format(cardMonth.overMinor);
    final planned = currency.format(cardMonth.plannedMinor);
    final now = currency.format(cardMonth.amountMinor);
    return AnnotatedRegion(
      value: barsOn(_red),
      child: Scaffold(
        backgroundColor: _red,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: daysWidth),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final short = (box.maxHeight / 800).clamp(0.66, 1.0);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            reverse: true,
                            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: (box.maxHeight - 160).clamp(
                                  0,
                                  box.maxHeight,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ArtIcon(
                                    IconArt.card(cardMonth.card),
                                    size: 72 * short,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(height: 22),
                                  Semantics(
                                    label: over,
                                    excludeSemantics: true,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        over,
                                        textScaler: TextScaler.noScaling,
                                        style: TextStyle(
                                          fontFamily: 'Instrument Sans',
                                          fontFamilyFallback: const ['Rupee'],
                                          fontSize: 76 * short,
                                          height: 1,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: -4.2,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  BigTitle(
                                    'more than you planned on '
                                    '${cardMonth.card.name}',
                                    size: 34,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Planned $planned. It’s now $now.',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                          child: Row(
                            children: [
                              Expanded(
                                child: MainButton(
                                  'Why?',
                                  height: 108 * short,
                                  size: 28,
                                  radius: 30,
                                  outline: Colors.white,
                                  color: Colors.white,
                                  onPressed: () => unawaited(_why(context)),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: MainButton(
                                  'OK',
                                  height: 108 * short,
                                  size: 28,
                                  radius: 30,
                                  fill: Colors.white,
                                  color: _red,
                                  onPressed: () => Navigator.pop(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dark summary screen shown once every card due this week is checked.
class AllCheckedPage extends StatefulWidget {
  const AllCheckedPage({super.key, required this.store, required this.today});

  final AppStore store;
  final DateTime today;

  @override
  State<AllCheckedPage> createState() => _AllCheckedPageState();
}

class _AllCheckedPageState extends State<AllCheckedPage>
    with SingleTickerProviderStateMixin {
  late final _play = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1060),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _play.value = 1;
    } else {
      unawaited(_play.forward());
      unawaited(HapticFeedback.mediumImpact());
    }
  }

  @override
  void dispose() {
    _play.dispose();
    super.dispose();
  }

  String _summary(MonthPlan plan) {
    final currency = widget.store.currency;
    final diff = plan.differenceMinor;
    if (diff == 0) return 'Just as planned.';
    if (diff < 0) return '${currency.format(-diff)} less than planned.';
    final over = [
      for (final c in plan.cards)
        if (c.overMinor > 0) c,
    ]..sort((a, b) => b.overMinor.compareTo(a.overMinor));
    final totalText = '${currency.format(diff)} more than planned';
    if (over.isEmpty) return '$totalText.';
    String part(CardMonth c) =>
        '${currency.format(c.overMinor)} on ${c.card.name}';
    final detail = switch (over.length) {
      1 => part(over[0]),
      2 => '${part(over[0])} and ${part(over[1])}',
      _ => '${part(over[0])}, ${part(over[1])} and ${over.length - 2} more',
    };
    return '$totalText: $detail.';
  }

  int _part(int total) {
    final t = const Interval(
      0.25,
      1,
      curve: Curves.easeOutCubic,
    ).transform(_play.value);
    return t == 1 ? total : (total * t) ~/ 100 * 100;
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.store.month(widget.today);
    final currency = widget.store.currency;
    final total = plan.dueMinor;
    final month = monthName(widget.today.month);
    return AnnotatedRegion(
      value: barsOn(_ink),
      child: Scaffold(
        backgroundColor: _ink,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: daysWidth),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final short = (box.maxHeight / 800).clamp(0.66, 1.0);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            reverse: true,
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: (box.maxHeight - 150).clamp(
                                  0,
                                  box.maxHeight,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AnimatedBuilder(
                                    animation: _play,
                                    builder: (context, _) => Tick(
                                      size: (box.maxHeight * 0.32).clamp(
                                        72,
                                        210,
                                      ),
                                      color: Colors.white,
                                      drawn: const Interval(
                                        0.11,
                                        0.55,
                                        curve: Cubic(.6, 0, .2, 1),
                                      ).transform(_play.value),
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                  Semantics(
                                    label: currency.format(total),
                                    excludeSemantics: true,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: AnimatedBuilder(
                                        animation: _play,
                                        builder: (context, _) => Text(
                                          currency.format(_part(total)),
                                          textScaler: TextScaler.noScaling,
                                          style: const TextStyle(
                                            fontSize: 76,
                                            height: 1,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: -4.9,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  BigTitle('due in $month', size: 34),
                                  const SizedBox(height: 18),
                                  Text(
                                    _summary(plan),
                                    style: const TextStyle(
                                      fontSize: 18,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 28),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                          child: Row(
                            children: [
                              Expanded(
                                child: MainButton(
                                  'See all',
                                  height: 108 * short,
                                  size: 28,
                                  radius: 30,
                                  outline: Colors.white,
                                  color: Colors.white,
                                  onPressed: () =>
                                      Navigator.pop(context, 'see_all'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: MainButton(
                                  'Done',
                                  height: 108 * short,
                                  size: 28,
                                  radius: 30,
                                  fill: Colors.white,
                                  color: _ink,
                                  onPressed: () => Navigator.pop(context, _ink),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
