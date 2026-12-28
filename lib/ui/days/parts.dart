import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/billing.dart';
import '../../core/money.dart';
import '../blocks/block.dart';
import '../icon_art.dart';
import '../theme.dart';

/// The widest a page gets on a small tablet.
const daysWidth = 560.0;

/// Status bar icons that can be read on [background].
SystemUiOverlayStyle barsOn(Color background) {
  final dark =
      ThemeData.estimateBrightnessForColor(background) == Brightness.dark;
  final icons = dark ? Brightness.light : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    statusBarIconBrightness: icons,
    systemNavigationBarIconBrightness: icons,
    statusBarBrightness: dark ? Brightness.dark : Brightness.light,
  );
}

/// A page with a back button, contents that scroll, and buttons that stay at
/// the bottom.
class DaysPage extends StatelessWidget {
  const DaysPage({
    super.key,
    required this.children,
    this.head = const [],
    this.paint,
    this.bottom = const [],
    this.trailing,
    this.onBack,
    this.controller,
  });

  /// What the page is about, above [children].
  final List<Widget> head;

  /// Where pages are made of blocks, the head is one in this colour.
  final BlockPaint? paint;

  final List<Widget> children;
  final List<Widget> bottom;
  final Widget? trailing;
  final VoidCallback? onBack;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final paint = context.blocks ? this.paint : null;
    return DaysFrame(
      bar: paint == null,
      trailing: trailing,
      onBack: onBack,
      bottom: bottom,
      body: ListView(
        controller: controller,
        padding: paint == null
            ? const EdgeInsets.fromLTRB(24, 10, 24, 20)
            : const EdgeInsets.fromLTRB(16, 16, 16, 20),
        children: paint == null
            ? [...head, ...children]
            : [
                _block(context, paint),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  ),
                ),
              ],
      ),
    );
  }

  Widget _block(BuildContext context, BlockPaint paint) => Theme(
    data: filledTheme(context, paint.fill, paint.on),
    child: Block(
      paint: paint,
      radius: 32,
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Transform.translate(
            offset: const Offset(-12, 0),
            child: Row(
              children: [
                BackTo(onPressed: onBack),
                const SizedBox(width: 12),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Transform.translate(
                      offset: const Offset(20, 0),
                      child: trailing,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...head,
        ],
      ),
    ),
  );
}

/// The same around contents that scroll by themselves.
class DaysFrame extends StatelessWidget {
  const DaysFrame({
    super.key,
    required this.body,
    this.bottom = const [],
    this.trailing,
    this.onBack,
    this.bar = true,
  });

  final Widget body;

  /// Whether the back button is in a row of its own at the top.
  final bool bar;
  final List<Widget> bottom;
  final Widget? trailing;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => AnnotatedRegion(
    value: barsOn(context.colors.background),
    child: Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: daysWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (bar)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 24, 0),
                    child: Row(
                      children: [
                        BackTo(onPressed: onBack),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: trailing,
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(child: body),
                if (bottom.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: bottom,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class BackTo extends StatelessWidget {
  const BackTo({super.key, this.onPressed});
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Back',
    onPressed: onPressed ?? () => Navigator.maybePop(context),
    icon: CustomPaint(
      size: const Size.square(26),
      painter: _LinePainter(
        const [
          [Offset(15, 5), Offset(8, 12), Offset(15, 19)],
        ],
        context.colors.ink,
        2.2,
      ),
    ),
  );
}

/// A few strokes drawn in a 24 x 24 box.
class _LinePainter extends CustomPainter {
  const _LinePainter(this.lines, this.color, this.width);
  final List<List<Offset>> lines;
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final l in lines) {
      canvas.drawPath(Path()..addPolygon(l, false), p);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.color != color;
}

/// The tick. [drawn] goes from 0 to 1 as it is drawn.
class Tick extends StatelessWidget {
  const Tick({
    super.key,
    required this.size,
    required this.color,
    this.drawn = 1,
  });
  final double size;
  final Color color;
  final double drawn;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _TickPainter(color, drawn));
}

class _TickPainter extends CustomPainter {
  const _TickPainter(this.color, this.drawn);
  final Color color;
  final double drawn;

  @override
  void paint(Canvas canvas, Size size) {
    if (drawn <= 0) return;
    canvas.scale(size.width / 24);
    final whole = Path()
      ..moveTo(4, 13.2)
      ..lineTo(9, 18.2)
      ..lineTo(20, 6);
    final line = whole.computeMetrics().first;
    canvas.drawPath(
      line.extractPath(0, line.length * drawn),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_TickPainter old) =>
      old.drawn != drawn || old.color != color;
}

/// The red round button that adds something.
class PlusButton extends StatelessWidget {
  const PlusButton({super.key, required this.onPressed, this.size = 52});
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Add a payment',
    child: Material(
      color: context.colors.accent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox.square(
          dimension: size,
          child: Center(
            child: CustomPaint(
              size: Size.square(size * 0.45),
              painter: _LinePainter(
                const [
                  [Offset(12, 4), Offset(12, 20)],
                  [Offset(4, 12), Offset(20, 12)],
                ],
                context.colors.onAccent,
                3,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class BigTitle extends StatelessWidget {
  const BigTitle(this.text, {super.key, this.size = 42});
  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Text(
        text,
        style: TextStyle(
          fontSize: size,
          height: 1.02,
          fontWeight: FontWeight.w600,
          letterSpacing: size * -0.05,
        ),
      ),
    ),
  );
}

/// A heading over a field or a group of choices.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.top = 22});
  final String text;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top, bottom: 10),
    child: Text(
      text,
      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
    ),
  );
}

/// The icon at the top of a page. With [onTap] it can be changed.
class HeadIcon extends StatelessWidget {
  const HeadIcon(this.art, {super.key, this.onTap});
  final IconArt art;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // On a block the icon needs no tile of its own.
    final bare = context.blocks;
    final shape = BorderRadius.circular(22);
    final tile = Material(
      color: bare ? Colors.transparent : c.accent,
      borderRadius: shape,
      child: InkWell(
        borderRadius: shape,
        onTap: onTap,
        child: SizedBox.square(
          dimension: 72,
          child: Center(
            child: ArtIcon(
              art,
              size: bare ? 72 : 50,
              color: bare ? c.ink : c.onAccent,
            ),
          ),
        ),
      ),
    );
    return onTap == null
        ? tile
        : Semantics(
            button: true,
            label: 'Change the icon',
            excludeSemantics: true,
            onTap: onTap,
            child: tile,
          );
  }
}

/// The main button on a page.
class MainButton extends StatelessWidget {
  const MainButton(
    this.text, {
    super.key,
    required this.onPressed,
    this.fill,
    this.color,
    this.outline,
    this.height = 72,
    this.size = 23,
    this.radius = 26,
  });

  final String text;
  final VoidCallback? onPressed;

  /// Red unless given, or ink where pages are made of blocks.
  final Color? fill, color;

  /// Draws only an edge in this colour instead of filling it.
  final Color? outline;
  final double height, size, radius;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final edge = outline;
    final style = FilledButton.styleFrom(
      backgroundColor: edge == null ? fill ?? c.accent : Colors.transparent,
      foregroundColor: edge ?? color ?? c.onAccent,
      disabledBackgroundColor: context.blocks
          ? c.chip
          : const Color(0xFF5B6066),
      disabledForegroundColor: context.blocks ? c.muted : Colors.white,
      minimumSize: Size(0, height),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      side: edge == null
          ? BorderSide.none
          : BorderSide(color: edge, width: height > 90 ? 3 : 2.5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
      ),
      textStyle: TextStyle(
        fontFamily: 'Instrument Sans',
        fontFamilyFallback: const ['Rupee'],
        fontSize: size,
        height: 1.1,
        fontWeight: FontWeight.w600,
        letterSpacing: size * -0.022,
      ),
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: FilledButton(
        style: style,
        onPressed: onPressed,
        child: Text(text, textAlign: TextAlign.center),
      ),
    );
  }
}

/// A quiet, underlined action.
class LineButton extends StatelessWidget {
  const LineButton(this.text, {super.key, required this.onPressed, this.color});
  final String text;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? context.colors.ink;
    return TextButton(
      style: TextButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      onPressed: onPressed,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w500,
          decoration: TextDecoration.underline,
          decorationColor: ink,
        ),
      ),
    );
  }
}

/// One of a few choices in a row. Selected ones are filled in.
class Choice extends StatelessWidget {
  const Choice(
    this.text, {
    super.key,
    required this.on,
    required this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 6),
  });
  final String text;
  final bool on;
  final VoidCallback onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on
            ? c.ink
            : context.blocks
            ? c.chip
            : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: context.blocks
              ? BorderSide.none
              : BorderSide(color: c.ink, width: 2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 52),
            child: Padding(
              padding: padding,
              child: Center(
                widthFactor: 1,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: on ? c.background : c.ink,
                    ),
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

/// Choices side by side, sharing the width by how long their words are.
class ChoiceRow extends StatelessWidget {
  const ChoiceRow({super.key, required this.children, this.shares});
  final List<Widget> children;
  final List<int>? shares;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (i, child) in children.indexed) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(flex: shares?[i] ?? 1, child: child),
      ],
    ],
  );
}

/// Opens a page at once, for when something on the screen has already moved.
Route<T> cut<T>(Widget page) => PageRouteBuilder<T>(
  transitionDuration: const Duration(milliseconds: 160),
  reverseTransitionDuration: Duration.zero,
  pageBuilder: (_, _, _) => page,
  transitionsBuilder: (_, a, _, child) =>
      FadeTransition(opacity: a, child: child),
);

/// Puts the commas in as someone types: 18000 becomes 18,000.
class PriceInputFormatter extends TextInputFormatter {
  const PriceInputFormatter(this.currency);
  final Currency currency;

  /// Groups typed digits (with at most two decimal digits) according to
  /// [currency]. Returns null when more than 9 whole digits are present.
  static String? formatTyped(Currency currency, String raw) {
    final typed = raw.replaceAll(RegExp('[^0-9.]'), '');
    final dot = typed.indexOf('.');
    var whole = dot < 0 ? typed : typed.substring(0, dot);
    whole = whole.replaceFirst(RegExp('^0+(?=[0-9])'), '');
    if (whole.length > 9) return null;
    var text = whole.isEmpty ? '' : currency.group(whole);
    if (dot >= 0) {
      final rest = typed.substring(dot + 1).replaceAll('.', '');
      text =
          '${text.isEmpty ? '0' : text}.'
          '${rest.length > 2 ? rest.substring(0, 2) : rest}';
    }
    return text;
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue old,
    TextEditingValue now,
  ) {
    final text = formatTyped(currency, now.text);
    if (text == null) return old;
    // Stay after the same digit, wherever the commas went.
    final end = now.selection.end < 0 ? now.text.length : now.selection.end;
    final digits = now.text
        .substring(0, end)
        .replaceAll(RegExp('[^0-9.]'), '')
        .length;
    var at = 0, seen = 0;
    while (at < text.length && seen < digits) {
      if (text[at] != ',') seen++;
      at++;
    }
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(
        offset: end == now.text.length ? text.length : at,
      ),
    );
  }
}

/// Shows a SnackBar with Undo for ~6 seconds, or until closed with a screen
/// reader.
void showUndoSnack(
  ScaffoldMessengerState messenger, {
  required String message,
  required bool accessible,
  required Future<void> Function() onUndo,
}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: accessible
            ? const Duration(days: 1)
            : const Duration(seconds: 6),
        showCloseIcon: accessible,
        content: Text(message),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => unawaited(onUndo()),
        ),
      ),
    );
}

const cycleChoices = [
  (BillingCycle.weekly, 'Week', 10),
  (BillingCycle.monthly, 'Month', 12),
  (BillingCycle.quarterly, '3 months', 16),
  (BillingCycle.yearly, 'Year', 9),
  (BillingCycle.once, 'Once', 10),
];

/// Big currency + price input with an ink line underneath.
class PriceField extends StatelessWidget {
  const PriceField({
    super.key,
    required this.controller,
    required this.currency,
    required this.onChanged,
    this.label = 'What does it cost?',
    this.autofocus = false,
  });

  final TextEditingController controller;
  final Currency currency;
  final ValueChanged<String> onChanged;
  final String label;
  final bool autofocus;

  static TextStyle style(Color color) => TextStyle(
    fontFamily: 'Instrument Sans',
    fontFamilyFallback: const ['Rupee'],
    fontSize: 60,
    height: 1.1,
    fontWeight: FontWeight.w600,
    letterSpacing: -3,
    color: color,
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MediaQuery.withNoTextScaling(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(currency.symbol, style: style(c.ink)),
              const SizedBox(width: 2),
              Expanded(
                child: Semantics(
                  label: label,
                  child: TextField(
                    controller: controller,
                    autofocus: autofocus,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [PriceInputFormatter(currency)],
                    onChanged: onChanged,
                    style: style(c.ink),
                    cursorColor: c.accent,
                    decoration: InputDecoration(
                      hintText: '0',
                      hintStyle: style(c.faint),
                      filled: false,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Container(height: 3, color: c.ink),
      ],
    );
  }
}

/// Outlined picker box used for dates and times on phone pages.
class PickerBox extends StatelessWidget {
  const PickerBox({
    super.key,
    required this.text,
    required this.icon,
    required this.onTap,
  });

  final String text;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: c.ink, width: 2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(text, style: const TextStyle(fontSize: 19)),
                ),
                const SizedBox(width: 8),
                Icon(icon, color: c.ink, size: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Asks before moving an item that is already on another card.
Future<bool> confirmMoveCard(
  BuildContext context, {
  required String itemName,
  required String fromCard,
  required String toCard,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Move $itemName?'),
        content: Text(
          'It’s on $fromCard right now. Move it to '
          '${toCard.isEmpty ? 'this card' : toCard}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Move'),
          ),
        ],
      ),
    ) ??
    false;

String formatEditablePrice(Currency currency, int minor) =>
    minor == 0 ? '' : currency.format(minor).substring(currency.symbol.length);
