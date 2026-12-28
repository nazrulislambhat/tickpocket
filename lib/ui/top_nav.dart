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
const pageWidth = 1408.0;

/// The tabs along the top of a computer, and one button that adds whatever the
/// page is about.
class TopNav extends StatelessWidget {
  const TopNav({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onSelected,
    required this.add,
    required this.onAdd,
  });
  final List<String> tabs;
  final int selected;
  final ValueChanged<int> onSelected;
  final String add;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: SafeArea(
        bottom: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: pageWidth),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(40, 20, 40, 4),
              child: Row(
                children: [
                  // Shrinks a little rather than pushing the button away.
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          BrandMark(size: 34, color: c.ink),
                          const SizedBox(width: 6),
                          const BrandName(size: 22),
                          const SizedBox(width: 30),
                          for (final (i, label) in tabs.indexed)
                            NavTab(
                              label,
                              on: i == selected,
                              onTap: () => onSelected(i),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  AddButton(add, onPressed: onAdd),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The same at the bottom of a phone, within reach of a thumb.
class BottomNav extends StatelessWidget {
  const BottomNav({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onSelected,
    required this.add,
    required this.onAdd,
  });
  final List<String> tabs;
  final int selected;
  final ValueChanged<int> onSelected;

  /// What the button does, for screen readers. It only shows "Add".
  final String add;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.3,
    child: SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 16, 10),
            child: Row(
              children: [
                for (final (i, label) in tabs.indexed)
                  NavTab(
                    label,
                    on: i == selected,
                    line: true,
                    onTap: () => onSelected(i),
                  ),
                const Spacer(),
                AddButton('Add', label: add, onPressed: onAdd),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class NavTab extends StatelessWidget {
  const NavTab(
    this.label, {
    super.key,
    required this.on,
    required this.onTap,
    this.line = false,
  });
  final String label;
  final bool on;

  /// Marks the chosen one with a line under it.
  final bool line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: on,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: DecoratedBox(
              // On a computer too, so that colour isn't the only sign.
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: on ? c.ink : Colors.transparent,
                    width: 3,
                  ),
                ),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: line ? 6 : 4),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: line ? 20 : 18,
                    height: 1.2,
                    letterSpacing: -0.5,
                    fontWeight: FontWeight.w600,
                    color: on ? c.ink : c.muted,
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

class AddButton extends StatelessWidget {
  const AddButton(this.text, {super.key, required this.onPressed, this.label});
  final String text;
  final String? label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      minimumSize: const Size(0, 52),
      padding: const EdgeInsets.symmetric(horizontal: 26),
      textStyle: const TextStyle(
        fontFamily: 'Instrument Sans',
        fontSize: 18,
        letterSpacing: -0.3,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      backgroundColor: context.colors.button,
      foregroundColor: context.colors.onButton,
    ),
    onPressed: onPressed,
    child: Text(text, semanticsLabel: label),
  );
}
