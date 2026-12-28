import 'package:flutter/material.dart';

import 'brand_mark.dart';
import 'theme.dart';

/// Computers and large tablets get the tabs along the top instead.
bool isWide(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  // A phone on its side is wide too, but far too short.
  return size.width >= 900 && size.height >= 480;
}

/// Wide enough for two-column editorial views and tables.
bool isRoomy(BuildContext context) => MediaQuery.sizeOf(context).width >= 1100;

/// How wide a single column of rows may grow.
double columnWidth(BuildContext context) => isWide(context) ? 680 : 480;

/// The widest a page's contents grow on a very large screen.
const pageWidth = 1200.0;

class TopNav extends StatelessWidget {
  const TopNav({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.onAdd,
    this.showCards = false,
    this.onAddCard,
  });
  final int selected;
  final ValueChanged<int> onSelected;
  final VoidCallback onAdd;
  final bool showCards;
  final VoidCallback? onAddCard;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = [
      'Overview',
      if (showCards) 'Cards',
      'Everything',
      'Settings',
    ];
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.background,
          border: Border(bottom: BorderSide(color: c.line)),
        ),
        child: SafeArea(
          bottom: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: pageWidth),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(32, 12, 32, 12),
                child: Row(
                  children: [
                    // Shrinks a little rather than pushing Add off the edge.
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          children: [
                            const BrandMark(size: 30),
                            const SizedBox(width: 6),
                            const BrandName(size: 19),
                            const SizedBox(width: 28),
                            for (final (i, label) in items.indexed)
                              Padding(
                                padding: const EdgeInsets.only(right: 4),
                                child: _tab(context, i, label),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Tooltip(
                      message: 'Add a renewal',
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 42),
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          backgroundColor: c.accent,
                          foregroundColor: c.onAccent,
                        ),
                        onPressed: onAdd,
                        child: const Text('Add'),
                      ),
                    ),
                    if (onAddCard != null) ...[
                      const SizedBox(width: 8),
                      PopupMenuButton<String>(
                        tooltip: 'Add menu',
                        onSelected: (v) {
                          if (v == 'card') {
                            onAddCard!();
                          } else {
                            onAdd();
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'payments',
                            child: Text('Add payments'),
                          ),
                          PopupMenuItem(
                            value: 'card',
                            child: Text('Add a card'),
                          ),
                        ],
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: c.paper,
                            border: Border.all(color: c.line),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.keyboard_arrow_down,
                            color: c.ink,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, int i, String label) {
    final c = context.colors;
    final on = i == selected;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? c.paper : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: on ? c.line : Colors.transparent),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onSelected(i),
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                  color: on ? c.ink : c.muted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
