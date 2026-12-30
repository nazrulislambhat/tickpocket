import 'package:flutter/material.dart';

import '../../core/blocks.dart';
import '../../core/cards.dart';
import '../days/parts.dart' show Tick;
import '../icon_art.dart';
import '../theme.dart';

/// Red means one thing: this needs you now.
const blockRed = Color(0xFFC5161D);
const _ink = Color(0xFF17181C);

/// A block's fill and what is written on it.
typedef BlockPaint = ({Color fill, Color on});

const BlockPaint redPaint = (fill: blockRed, on: Colors.white);
const BlockPaint greenPaint = (fill: Color(0xFF0E7A4B), on: Colors.white);

extension BlockHuePaint on BlockHue {
  /// Every pair has a contrast of at least 4.5 to 1.
  BlockPaint paintOn(Brightness page) => switch (this) {
    BlockHue.orange => (fill: const Color(0xFFB84300), on: Colors.white),
    BlockHue.violet => (fill: const Color(0xFF6B3FD4), on: Colors.white),
    BlockHue.yellow => (fill: const Color(0xFFFFC530), on: _ink),
    BlockHue.teal => (fill: const Color(0xFF0B6E8A), on: Colors.white),
    BlockHue.magenta => (fill: const Color(0xFFB0246F), on: Colors.white),
    // Ink would disappear on a dark page.
    BlockHue.ink => (
      fill: page == Brightness.dark ? const Color(0xFF33363D) : _ink,
      on: Colors.white,
    ),
    BlockHue.blue => (fill: const Color(0xFF1F4FD8), on: Colors.white),
    BlockHue.green => greenPaint,
  };
}

extension BlockContext on BuildContext {
  BlockPaint hue(BlockHue h) => h.paintOn(Theme.of(this).brightness);

  /// For what is done, or not chosen.
  BlockPaint get quietPaint => (fill: colors.chip, on: colors.ink);

  /// How much bigger than usual text is, up to what a block can hold.
  double get textGrowth =>
      (MediaQuery.textScalerOf(this).scale(16) / 16).clamp(1.0, maxBlockText);
}

/// Text in a block grows this much at most; the block grows with it.
const maxBlockText = 1.6;

/// The icon someone chose for a card. Pictures of real bank cards are for the
/// Android app; here a card is a name and a colour.
IconArt cardIcon(PayCard card) => switch (IconArt.card(card)) {
  CardMockupArt() => ShapeArt.icon('credit-card'),
  final art => art,
};

/// A coloured block. With [onTap] it is a button, read out as [label].
class Block extends StatefulWidget {
  const Block({
    super.key,
    required this.paint,
    required this.child,
    this.onTap,
    this.label,
    this.selected,
    this.radius = 28,
    this.padding = const EdgeInsets.all(18),
  });

  final BlockPaint paint;
  final Widget child;
  final VoidCallback? onTap;
  final String? label;
  final bool? selected;
  final double radius;
  final EdgeInsets padding;

  @override
  State<Block> createState() => _BlockState();
}

class _BlockState extends State<Block> {
  bool _focused = false;
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.paint.on;
    final shape = BorderRadius.circular(widget.radius);
    final quiet = MediaQuery.disableAnimationsOf(context);
    final interactive = widget.onTap != null;
    final inside = MediaQuery.withClampedTextScaling(
      maxScaleFactor: maxBlockText,
      child: Padding(
        padding: widget.padding,
        child: IconTheme(
          data: IconThemeData(color: on),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: on),
            child: widget.child,
          ),
        ),
      ),
    );
    final block = Material(
      color: widget.paint.fill,
      borderRadius: shape,
      clipBehavior: Clip.antiAlias,
      child: !interactive
          ? inside
          : InkWell(
              onTap: widget.onTap,
              onFocusChange: (f) => setState(() => _focused = f),
              onHover: (h) => setState(() => _hovered = h),
              onTapDown: (_) => setState(() => _pressed = true),
              onTapUp: (_) => setState(() => _pressed = false),
              onTapCancel: () => setState(() => _pressed = false),
              hoverColor: on.withValues(alpha: 0.07),
              focusColor: Colors.transparent,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: shape,
                  border: Border.all(
                    color: _focused ? on : Colors.transparent,
                    width: 4,
                  ),
                ),
                child: inside,
              ),
            ),
    );
    if (!interactive) return block;
    final scale = quiet
        ? 1.0
        : _pressed
        ? 0.975
        : _hovered
        ? 1.006
        : 1.0;
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      onTap: widget.onTap,
      excludeSemantics: widget.label != null,
      child: AnimatedScale(
        scale: scale,
        duration: quiet ? Duration.zero : const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: block,
      ),
    );
  }
}

/// Framed porcelain stage used on wide screens to group related blocks cleanly.
class SandboxFrame extends StatelessWidget {
  const SandboxFrame({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.radius = 30,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.paperBack,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: c.line),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// One-shot animated progress bar for a card's open statement cycle.
class AnimatedCycleBar extends StatelessWidget {
  const AnimatedCycleBar({
    super.key,
    required this.value,
    required this.color,
    this.height = 5,
  });

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);
    final quiet = MediaQuery.disableAnimationsOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: SizedBox(
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(color: color.withValues(alpha: 0.24)),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: quiet ? clamped : 0.0, end: clamped),
            duration: quiet ? Duration.zero : const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
            builder: (context, t, _) => Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: t,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Words in a block: tight, and never cut in the middle of a price.
class BlockText extends StatelessWidget {
  const BlockText(
    this.text, {
    super.key,
    required this.size,
    this.weight = FontWeight.w600,
    this.lines = 1,
    this.shrink = false,
  });
  final String text;
  final double size;
  final FontWeight weight;
  final int lines;

  /// Gets smaller rather than ending in dots. For prices and dates.
  final bool shrink;

  @override
  Widget build(BuildContext context) {
    final t = Text(
      text,
      maxLines: shrink ? 1 : lines,
      softWrap: !shrink,
      overflow: shrink ? TextOverflow.visible : TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: size,
        height: size > 30 ? 1.04 : 1.18,
        fontWeight: weight,
        letterSpacing: size * (weight == FontWeight.w600 ? -0.04 : -0.012),
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return shrink
        ? FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: t,
          )
        : t;
  }
}

/// A block for one payment or card: a big icon, then its name and a line of
/// detail. It fills whatever space it is given.
class IconBlock extends StatelessWidget {
  const IconBlock({
    super.key,
    required this.paint,
    required this.art,
    required this.name,
    required this.detail,
    required this.onTap,
    this.label,
    this.selected,
    this.size = 20,
    this.radius = 26,
    this.tick = false,
  });

  final BlockPaint paint;

  /// None shows a tick, or nothing.
  final IconArt? art;
  final String name;
  final String detail;
  final VoidCallback? onTap;
  final String? label;
  final bool? selected;

  /// Of the name. The detail and the space around it follow.
  final double size;
  final double radius;
  final bool tick;

  @override
  Widget build(BuildContext context) {
    final pad = size >= 30 ? 26.0 : (size >= 22 ? 20.0 : 15.0);
    return Block(
      paint: paint,
      radius: radius,
      padding: EdgeInsets.all(pad),
      onTap: onTap,
      selected: selected,
      label: label ?? (detail.isEmpty ? name : '$name, $detail'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The icon takes the space that is left, so words always fit.
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final side = (box.biggest.shortestSide * 0.86).clamp(
                  0.0,
                  size * 5.2,
                );
                if (side < 14) return const SizedBox();
                return Align(
                  alignment: Alignment.topLeft,
                  child: Transform.translate(
                    // The shapes have a little room around them.
                    offset: Offset(-side * 0.08, -side * 0.06),
                    child: switch (art) {
                      final a? => ArtIcon(a, size: side, color: paint.on),
                      null when tick => Tick(size: side * 0.8, color: paint.on),
                      null => const SizedBox(),
                    },
                  ),
                );
              },
            ),
          ),
          BlockText(name, size: size, lines: size >= 30 ? 2 : 1),
          if (detail.isNotEmpty)
            BlockText(
              detail,
              size: (size * 0.82).clamp(15.0, 28.0),
              weight: FontWeight.w500,
              shrink: true,
            ),
        ],
      ),
    );
  }
}

/// Lays blocks out in rows, the first ones biggest.
class BlockRows extends StatelessWidget {
  const BlockRows({
    super.key,
    required this.blocks,
    required this.most,
    this.gap = 8,
    this.lead = 1.0,
  });

  /// Each is told how big its words may be.
  final List<Widget Function(double size)> blocks;

  /// How many fit in a row.
  final int most;
  final double gap;

  /// How much wider the first block is than the one beside it.
  final double lead;

  @override
  Widget build(BuildContext context) {
    final grow = context.textGrowth;
    final rows = blockRows(blocks.length, most: most);
    final few = rows.length <= 2;
    var i = 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (r, n) in rows.indexed) ...[
          if (r > 0) SizedBox(height: gap),
          SizedBox(
            height:
                switch ((r, n)) {
                  (0, _) => few ? 228.0 : 196.0,
                  (_, 3) => few ? 152.0 : 122.0,
                  _ => 148.0,
                } *
                grow,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var k = 0; k < n; k++) ...[
                  if (k > 0) SizedBox(width: gap),
                  Expanded(
                    flex: r == 0 && k == 0 && n > 1
                        ? (lead * 100).round()
                        : 100,
                    child: blocks[i++](
                      r == 0 && k == 0 ? 25 : (n == 3 ? 17 : 19),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// The big number at the top of a page, and what it is.
class BigNumber extends StatelessWidget {
  const BigNumber({
    super.key,
    required this.amount,
    required this.words,
    required this.size,
  });
  final String amount;
  final String words;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      header: true,
      label: '$amount $words',
      excludeSemantics: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: maxBlockText,
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: size * 0.16,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.bottomLeft,
              child: Text(
                amount,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: size,
                  height: 1.02,
                  fontWeight: FontWeight.w600,
                  letterSpacing: size * -0.062,
                  color: c.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(bottom: size * 0.11),
              child: Text(
                words,
                style: TextStyle(
                  fontSize: (size * 0.31).clamp(20.0, 32.0),
                  height: 1.1,
                  fontWeight: FontWeight.w600,
                  letterSpacing: size * -0.011,
                  color: c.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
