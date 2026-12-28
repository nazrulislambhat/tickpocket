import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/billing.dart';
import '../../core/cards.dart';
import '../../data/store.dart';
import '../theme.dart';
import 'parts.dart';

/// Asks whether to keep or delete a card's expenses, then deletes the card.
/// Pops with [DeletedCard] when deleted, or null when kept.
class CardDeletePage extends StatefulWidget {
  const CardDeletePage({super.key, required this.store, required this.card});

  final AppStore store;
  final PayCard card;

  @override
  State<CardDeletePage> createState() => _CardDeletePageState();
}

class _CardDeletePageState extends State<CardDeletePage> {
  bool _withItems = false;
  bool _busy = false;

  String _summary(List<Subscription> items) {
    if (items.length == 1) return '${items[0].name}.';
    if (items.length == 2) return '${items[0].name} and ${items[1].name}.';
    final rest = items.length - 2;
    return '${items[0].name}, ${items[1].name} and $rest more.';
  }

  Future<void> _delete() async {
    if (_busy) return;
    _busy = true;
    final navigator = Navigator.of(context);
    final gone = await widget.store.deleteCard(
      widget.card.id,
      withItems: _withItems,
    );
    if (!mounted) return;
    navigator.pop(gone);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = [
      for (final s in widget.store.items)
        if (s.cardId == widget.card.id) s,
    ];
    final count = items.length;
    return DaysPage(
      bottom: [
        ChoiceRow(
          children: [
            MainButton(
              'Keep card',
              outline: c.ink,
              onPressed: _busy ? null : () => Navigator.pop(context),
            ),
            MainButton(
              'Delete',
              onPressed: _busy ? null : () => unawaited(_delete()),
            ),
          ],
        ),
      ],
      children: [
        BigTitle('Delete ${widget.card.name}?'),
        const SizedBox(height: 16),
        Text(
          count == 0
              ? 'Its Sunday totals go too.'
              : 'Its Sunday totals go too. What about the $count '
                    '${count == 1 ? 'expense' : 'expenses'} on it?',
          style: const TextStyle(fontSize: 18, height: 1.45),
        ),
        if (count > 0) ...[
          const SizedBox(height: 22),
          _Option(
            title: 'Keep the expenses',
            subtitle: 'They stay in TickPocket, not on a card.',
            on: !_withItems,
            onTap: () => setState(() => _withItems = false),
          ),
          const SizedBox(height: 12),
          _Option(
            title: 'Delete them too',
            subtitle: _summary(items),
            on: _withItems,
            onTap: () => setState(() => _withItems = true),
          ),
        ],
      ],
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.title,
    required this.subtitle,
    required this.on,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? c.ink : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: c.ink, width: 2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 74),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: on ? c.background : c.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.35,
                    color: on ? c.background.withValues(alpha: 0.85) : c.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
