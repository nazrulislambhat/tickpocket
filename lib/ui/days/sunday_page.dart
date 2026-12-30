import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/cards.dart';
import '../../core/dates.dart';
import '../../data/store.dart';
import '../brand_mark.dart';
import '../icon_art.dart';
import 'flip_number.dart';
import 'motion.dart';
import 'parts.dart';

const _red = Color(0xFFC5161D);

/// The red Sunday card-check screen.
class SundayPage extends StatelessWidget {
  const SundayPage({
    super.key,
    required this.store,
    required this.plan,
    required this.today,
    required this.onStart,
    required this.onLater,
    required this.onSeeMonth,
    this.onSettings,
  });

  final AppStore store;
  final MonthPlan plan;
  final DateTime today;
  final VoidCallback onStart;
  final VoidCallback onLater;
  final VoidCallback onSeeMonth;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) => AnnotatedRegion(
    value: barsOn(_red),
    child: Scaffold(
      backgroundColor: _red,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: daysWidth),
            child: SundayView(
              store: store,
              plan: plan,
              today: today,
              onStart: onStart,
              onLater: onLater,
              onSeeMonth: onSeeMonth,
              onSettings: onSettings,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Contents of the red Sunday card-check screen, usable inside [DaysHome] or
/// [SundayPage].
class SundayView extends StatefulWidget {
  const SundayView({
    super.key,
    required this.store,
    required this.plan,
    required this.today,
    required this.onStart,
    required this.onLater,
    required this.onSeeMonth,
    this.onSettings,
  });

  final AppStore store;
  final MonthPlan plan;
  final DateTime today;
  final VoidCallback onStart;
  final VoidCallback onLater;
  final VoidCallback onSeeMonth;
  final VoidCallback? onSettings;

  @override
  State<SundayView> createState() => _SundayViewState();
}

class _SundayViewState extends State<SundayView>
    with SingleTickerProviderStateMixin {
  late final _icon = AnimationController(vsync: this);
  bool _started = false;
  Moves _moves = Moves.still;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _moves = Moves.still;
      _icon.value = 1;
    } else {
      _moves = Moves.enter('credit-card');
      _icon.duration = _moves.length;
      unawaited(_icon.forward(from: 0));
    }
  }

  @override
  void dispose() {
    _icon.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.plan.toCheck.length;
    final month = monthName(widget.today.month);
    final due = widget.store.currency.format(widget.plan.dueMinor);
    final when = widget.today.weekday == DateTime.sunday
        ? 'this Sunday'
        : 'this week';
    final cardsWord = count == 1 ? 'card' : 'cards';

    return LayoutBuilder(
      builder: (context, box) {
        final sideways = box.maxWidth > box.maxHeight * 1.15;
        final short = (box.maxHeight / 800).clamp(0.66, 1.0);
        final top = Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 16, 0),
          child: _top(month),
        );
        final words = _words(
          count: count,
          cardsWord: cardsWord,
          when: when,
          due: due,
          month: month,
          short: short,
        );
        if (sideways) {
          return Row(
            children: [
              Expanded(child: _art()),
              Expanded(
                child: Column(
                  children: [
                    top,
                    Expanded(
                      child: SingleChildScrollView(
                        reverse: true,
                        child: words,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            top,
            Expanded(child: _art()),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: max(0.0, box.maxHeight - 62),
              ),
              child: SingleChildScrollView(
                reverse: true,
                child: words,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _top(String month) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      const SizedBox(
        width: 48,
        height: 48,
        child: Center(child: BrandMark(size: 36, color: Colors.white)),
      ),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          LineButton(
            'See $month',
            color: Colors.white,
            onPressed: widget.onSeeMonth,
          ),
          if (widget.onSettings != null)
            IconButton(
              tooltip: 'Settings',
              onPressed: widget.onSettings,
              icon: const Icon(Icons.settings_outlined, color: Colors.white),
            ),
        ],
      ),
    ],
  );

  Widget _art() => LayoutBuilder(
    builder: (context, box) {
      final size = max(0.0, min(box.maxWidth - 12, box.maxHeight));
      if (size < 40) return const SizedBox();
      return Align(
        alignment: const Alignment(-1, 0.2),
        child: Padding(
          padding: const EdgeInsets.only(left: 6),
          child: AnimatedBuilder(
            animation: _icon,
            builder: (context, child) {
              final pose = _moves.at(_icon.value);
              return Opacity(
                opacity: pose.opacity,
                child: Transform(
                  alignment: Alignment.center,
                  transform: pose.matrix(size),
                  child: child,
                ),
              );
            },
            child: SizedBox.square(
              dimension: size,
              child: ArtIcon(
                IconArt.of('icon:credit-card', 'Credit card'),
                size: size,
                color: Colors.white,
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _words({
    required int count,
    required String cardsWord,
    required String when,
    required String due,
    required String month,
    required double short,
  }) {
    final want =
        32 *
        max(short, 0.8) *
        MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.25);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            label: '$count $cardsWord to check $when',
            excludeSemantics: true,
            child: LayoutBuilder(
              builder: (context, box) {
                final numSize = short * ('$count'.length > 1 ? 148.0 : 180.0);
                final numWidth = FlipNumber.widthOf('$count', numSize);
                final room = box.maxWidth - numWidth - 14;
                final lines = [cardsWord, 'to check', when];
                final wide = room > 140;
                final fontSize = wide ? min(want, 32.0) : want;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FlipNumber(
                      value: count,
                      size: numSize,
                      color: Colors.white,
                      plate: _red,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final line in lines)
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                line,
                                maxLines: 1,
                                textScaler: TextScaler.noScaling,
                                style: TextStyle(
                                  fontFamily: 'Instrument Sans',
                                  fontSize: fontSize,
                                  height: 1.06,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: fontSize * -0.04,
                                  color: Colors.white,
                                ),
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
          const SizedBox(height: 18),
          Text(
            '$due due in $month.',
            style: const TextStyle(
              fontSize: 18,
              height: 1.4,
              color: Colors.white,
            ),
          ),
          SizedBox(height: 26 * short),
          Row(
            children: [
              Expanded(
                child: MainButton(
                  'Later',
                  height: 108 * short,
                  size: 28,
                  radius: 30,
                  outline: Colors.white,
                  color: Colors.white,
                  onPressed: widget.onLater,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: MainButton(
                  'Start',
                  height: 108 * short,
                  size: 28,
                  radius: 30,
                  fill: Colors.white,
                  color: _red,
                  onPressed: widget.onStart,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
