import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../core/blocks.dart';
import '../days/parts.dart';
import '../top_nav.dart' show isWide;
import 'block.dart';

/// Without an account the list is only in this browser. Say so, and offer to
/// keep it.
class KeepSafe extends StatelessWidget {
  const KeepSafe({super.key, required this.onSignIn});
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final paint = context.hue(BlockHue.blue);
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: const [
        BlockText(
          kIsWeb ? 'Only in this browser' : 'Only on this phone',
          size: 22,
          lines: 2,
        ),
        SizedBox(height: 3),
        BlockText(
          kIsWeb
              ? 'Sign in to keep your list safe, and get reminders on your '
                    'Android phone.'
              : 'Sign in to keep your list safe and see it on a computer.',
          size: 17,
          weight: FontWeight.w500,
          lines: 5,
        ),
      ],
    );
    final button = MainButton(
      'Sign in',
      fill: paint.on,
      color: paint.fill,
      height: 56,
      size: 19,
      radius: 20,
      onPressed: onSignIn,
    );
    return Block(
      paint: paint,
      padding: const EdgeInsets.all(20),
      child: isWide(context)
          ? Row(
              children: [
                Expanded(child: words),
                const SizedBox(width: 24),
                SizedBox(width: 180, child: button),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [words, const SizedBox(height: 16), button],
            ),
    );
  }
}
