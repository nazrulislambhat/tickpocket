import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/money.dart';
import '../theme.dart';
import 'parts.dart';

/// Holds and edits the unformatted amount typed on [NumberPad] or a keyboard.
class PadAmount {
  PadAmount([this.raw = '']);

  /// Digits with at most one `.` and at most two decimal digits.
  /// Empty means nothing has been typed yet; `'0'` means zero was entered.
  String raw;

  bool get isEmpty => raw.isEmpty;
  int? get minor => raw.isEmpty ? null : parseMinor(raw);

  String formatted(Currency currency) =>
      PriceInputFormatter.formatTyped(currency, raw) ?? raw;

  bool digit(String d) {
    if (raw.contains('.')) {
      final dot = raw.indexOf('.');
      if (raw.length - dot > 2) return false;
      raw = '$raw$d';
      return true;
    }
    if (raw == '0') {
      raw = d;
      return true;
    }
    if (raw.length >= 9) return false;
    raw = '$raw$d';
    return true;
  }

  bool tripleZero() {
    if (raw.contains('.')) return false;
    if (raw.isEmpty) {
      raw = '0';
      return true;
    }
    if (raw == '0') return false;
    if (raw.length + 3 > 9) return false;
    raw = '${raw}000';
    return true;
  }

  bool dot() {
    if (raw.contains('.')) return false;
    raw = raw.isEmpty ? '0.' : '$raw.';
    return true;
  }

  bool backspace() {
    if (raw.isEmpty) return false;
    raw = raw.substring(0, raw.length - 1);
    return true;
  }

  void setMinor(int amountMinor) {
    if (amountMinor <= 0) {
      raw = '0';
      return;
    }
    final whole = amountMinor ~/ 100;
    final cents = amountMinor % 100;
    raw = cents == 0
        ? '$whole'
        : '$whole.${cents.toString().padLeft(2, '0')}';
  }
}

/// On-screen number pad and hardware keyboard handler for card totals.
class NumberPad extends StatelessWidget {
  const NumberPad({
    super.key,
    required this.currency,
    required this.amount,
    required this.onChanged,
    required this.onSubmit,
    this.keyHeight = 56,
  });

  final Currency currency;
  final PadAmount amount;
  final VoidCallback onChanged;
  final VoidCallback onSubmit;
  final double keyHeight;

  static KeyEventResult handleKey(
    KeyEvent event, {
    required PadAmount amount,
    required VoidCallback onChanged,
    required VoidCallback onSubmit,
  }) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final k = event.logicalKey;
    if (k == LogicalKeyboardKey.backspace) {
      if (amount.backspace()) onChanged();
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent &&
        (k == LogicalKeyboardKey.enter ||
            k == LogicalKeyboardKey.numpadEnter)) {
      onSubmit();
      return KeyEventResult.handled;
    }
    final ch = event.character;
    if (ch != null && ch.length == 1) {
      final code = ch.codeUnitAt(0);
      if (code >= 48 && code <= 57) {
        if (amount.digit(ch)) onChanged();
        return KeyEventResult.handled;
      }
      if (ch == '.') {
        if (amount.dot()) onChanged();
        return KeyEventResult.handled;
      }
    }
    final digit = _digitOf(k);
    if (digit != null) {
      if (amount.digit(digit)) onChanged();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.period ||
        k == LogicalKeyboardKey.numpadDecimal) {
      if (amount.dot()) onChanged();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  static String? _digitOf(LogicalKeyboardKey k) {
    if (k == LogicalKeyboardKey.digit0 || k == LogicalKeyboardKey.numpad0) {
      return '0';
    }
    if (k == LogicalKeyboardKey.digit1 || k == LogicalKeyboardKey.numpad1) {
      return '1';
    }
    if (k == LogicalKeyboardKey.digit2 || k == LogicalKeyboardKey.numpad2) {
      return '2';
    }
    if (k == LogicalKeyboardKey.digit3 || k == LogicalKeyboardKey.numpad3) {
      return '3';
    }
    if (k == LogicalKeyboardKey.digit4 || k == LogicalKeyboardKey.numpad4) {
      return '4';
    }
    if (k == LogicalKeyboardKey.digit5 || k == LogicalKeyboardKey.numpad5) {
      return '5';
    }
    if (k == LogicalKeyboardKey.digit6 || k == LogicalKeyboardKey.numpad6) {
      return '6';
    }
    if (k == LogicalKeyboardKey.digit7 || k == LogicalKeyboardKey.numpad7) {
      return '7';
    }
    if (k == LogicalKeyboardKey.digit8 || k == LogicalKeyboardKey.numpad8) {
      return '8';
    }
    if (k == LogicalKeyboardKey.digit9 || k == LogicalKeyboardKey.numpad9) {
      return '9';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final third = currency == Currency.inr ? '000' : '.';
    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      [third, '0', 'del'],
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (r, row) in rows.indexed) ...[
          if (r > 0) const SizedBox(height: 6),
          Row(
            children: [
              for (final (i, label) in row.indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _PadKey(
                    label: label,
                    height: keyHeight,
                    onTap: () {
                      final changed = switch (label) {
                        'del' => amount.backspace(),
                        '000' => amount.tripleZero(),
                        '.' => amount.dot(),
                        _ => amount.digit(label),
                      };
                      if (changed) onChanged();
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _PadKey extends StatelessWidget {
  const _PadKey({
    required this.label,
    required this.height,
    required this.onTap,
  });

  final String label;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDelete = label == 'del';
    return Semantics(
      button: true,
      label: isDelete ? 'Delete' : label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: c.chip,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: SizedBox(
            height: height.clamp(48, 64),
            child: Center(
              child: isDelete
                  ? Icon(Icons.backspace_outlined, color: c.ink, size: 24)
                  : Text(
                      label,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: label == '000' ? 21 : 26,
                        fontWeight: FontWeight.w500,
                        color: c.ink,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
