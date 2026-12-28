import 'package:flutter/material.dart';

import '../../core/blocks.dart';
import '../days/parts.dart';
import '../icon_art.dart';
import '../line_icon.dart';
import '../theme.dart';
import '../top_nav.dart' show isWide;
import 'block.dart';

/// Common things to pay for. Each lights up in its own colour when picked.
const _common = [
  'Rent', 'Gym', 'Electricity', 'Broadband', //
  'Phone', 'Music', 'Car loan', 'Insurance',
];

/// What someone sees with nothing added yet: the first question, not an
/// account.
class FirstPage extends StatelessWidget {
  const FirstPage({
    super.key,
    required this.picked,
    required this.onToggle,
    required this.onSearch,
    required this.onAdd,
    this.onSignIn,
  });

  final List<String> picked;
  final ValueChanged<String> onToggle;
  final VoidCallback onSearch;
  final VoidCallback onAdd;
  final VoidCallback? onSignIn;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wide = isWide(context);
    final n = picked.length;
    final across = wide ? 4 : (context.textGrowth > 1.45 ? 1 : 2);
    final gap = wide ? 14.0 : 8.0;
    final search = Semantics(
      button: true,
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: c.ink, width: 2.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onSearch,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                LineIcon(Line.search, size: 22, color: c.ink),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Search anything',
                    style: TextStyle(fontSize: 18, color: c.muted),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final add = MainButton(
      n == 0
          ? 'Pick one to start'
          : n == 1
          ? 'Add 1 payment'
          : 'Add $n payments',
      fill: c.button,
      color: c.onButton,
      height: 68,
      size: 22,
      radius: 24,
      onPressed: n == 0 ? null : onAdd,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: wide ? 20 : 0),
        Semantics(
          header: true,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Padding(
              padding: EdgeInsets.only(right: wide ? 0 : 40),
              child: Text(
                'What do you pay for?',
                style: TextStyle(
                  fontSize: wide ? 88 : 50,
                  height: 0.98,
                  fontWeight: FontWeight.w600,
                  letterSpacing: wide ? -5 : -3,
                  color: c.ink,
                ),
              ),
            ),
          ),
        ),
        SizedBox(height: wide ? 28 : 16),
        if (wide)
          Row(
            children: [
              Expanded(flex: 5, child: search),
              const SizedBox(width: 24),
              Expanded(
                flex: 6,
                child: Text(
                  'We count the days, and ask before each one takes your '
                  'money.',
                  style: TextStyle(fontSize: 18, height: 1.4, color: c.muted),
                ),
              ),
            ],
          )
        else
          search,
        SizedBox(height: gap + 2),
        for (var i = 0; i < _common.length; i += across) ...[
          if (i > 0) SizedBox(height: gap),
          SizedBox(
            height: (wide ? 190 : 110) * context.textGrowth,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var k = i; k < i + across; k++) ...[
                  if (k > i) SizedBox(width: gap),
                  Expanded(child: _tile(context, _common[k], wide)),
                ],
              ],
            ),
          ),
        ],
        SizedBox(height: wide ? 24 : 18),
        if (wide)
          Row(
            children: [
              SizedBox(width: 400, child: add),
              const SizedBox(width: 24),
              if (onSignIn != null)
                Flexible(
                  child: LineButton(
                    'I already have an account',
                    onPressed: onSignIn,
                  ),
                ),
            ],
          )
        else ...[
          add,
          if (onSignIn != null)
            LineButton('I already have an account', onPressed: onSignIn),
        ],
      ],
    );
  }

  Widget _tile(BuildContext context, String name, bool wide) {
    final on = picked.contains(name);
    final paint = on ? context.hue(usualHue(name)) : context.quietPaint;
    return Stack(
      fit: StackFit.expand,
      children: [
        IconBlock(
          paint: paint,
          art: IconArt.of('', name),
          name: name,
          detail: '',
          size: wide ? 24 : 19,
          selected: on,
          onTap: () => onToggle(name),
        ),
        if (on)
          Positioned(
            right: 16,
            top: 16,
            child: IgnorePointer(child: Tick(size: 26, color: paint.on)),
          ),
      ],
    );
  }
}
