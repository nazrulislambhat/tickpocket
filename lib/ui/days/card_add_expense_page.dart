import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/billing.dart';
import '../../core/cards.dart';
import '../../core/dates.dart';
import '../../core/money.dart';
import '../../data/store.dart';
import '../../services/reminders.dart';
import '../icon_art.dart';
import '../theme.dart';
import 'parts.dart';
import 'words.dart';

/// Adds a new or existing expense to a card.
class CardAddExpensePage extends StatefulWidget {
  const CardAddExpensePage({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
    required this.card,
  });

  final AppStore store;
  final Reminders reminders;
  final DateTime today;
  final PayCard card;

  @override
  State<CardAddExpensePage> createState() => _CardAddExpensePageState();
}

class _CardAddExpensePageState extends State<CardAddExpensePage> {
  final _name = TextEditingController();
  final _price = TextEditingController();
  BillingCycle _cycle = BillingCycle.monthly;
  late DateTime _date = widget.today;
  bool _showAll = false;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final today = widget.today;
    final first = DateTime(2000);
    final last = DateTime(today.year + 20, 12, 31);
    final initial = _date.isBefore(first)
        ? first
        : _date.isAfter(last)
        ? last
        : DateTime(_date.year, _date.month, _date.day);
    final d = await showDatePicker(
      context: context,
      helpText: 'Next payment',
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (d != null && mounted) setState(() => _date = dateOnly(d));
  }

  Future<void> _addExisting(Subscription s) async {
    if (_busy) return;
    final other = widget.store.findCard(s.cardId);
    if (other != null) {
      final ok = await confirmMoveCard(
        context,
        itemName: s.name,
        fromCard: other.name,
        toCard: widget.card.name,
      );
      if (!ok || !mounted) return;
    }
    _busy = true;
    final navigator = Navigator.of(context);
    await widget.store.putOnCard(s.id, widget.card.id);
    if (!mounted) return;
    navigator.pop(true);
  }

  Future<void> _saveNew() async {
    final name = _name.text.trim();
    final minor = parseMinor(_price.text);
    if (_busy || name.isEmpty || minor == null) return;
    _busy = true;
    final navigator = Navigator.of(context);
    final s = Subscription(
      id: AppStore.newId(),
      name: name,
      amountMinor: minor,
      cycle: _cycle,
      anchor: _date,
      color: neutralTile,
      reminders: [if (_cycle == BillingCycle.yearly) 10080, 2880, 0],
      minuteOfDay: widget.reminders.style.usualMinute,
      cardId: widget.card.id,
    );
    await widget.store.save(s);
    unawaited(widget.reminders.askIfNeeded());
    if (!mounted) return;
    navigator.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final available = [
      for (final s in widget.store.items)
        if (!s.cancelled && s.cardId != widget.card.id) s,
    ];
    final shown = _showAll ? available : available.take(5).toList();
    final remaining = available.length - shown.length;
    final trimmed = _name.text.trim();
    final minor = parseMinor(_price.text);
    return DaysPage(
      bottom: [
        MainButton(
          trimmed.isEmpty
              ? 'Give it a name'
              : minor == null
              ? 'Check the price'
              : 'Save',
          onPressed: _busy || trimmed.isEmpty || minor == null
              ? null
              : () => unawaited(_saveNew()),
        ),
      ],
      children: [
        const BigTitle('Add an expense'),
        const SizedBox(height: 6),
        Text(
          'Paid with ${widget.card.name}',
          style: TextStyle(fontSize: 16, color: c.muted),
        ),
        if (available.isNotEmpty) ...[
          const FieldLabel('Already in TickPocket'),
          for (final s in shown)
            _ExistingRow(
              item: s,
              price: priceEvery(s, widget.store.currency),
              otherCard: widget.store.findCard(s.cardId)?.name,
              onAdd: () => unawaited(_addExisting(s)),
            ),
          if (remaining > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: LineButton(
                '$remaining more',
                onPressed: () => setState(() => _showAll = true),
              ),
            ),
        ],
        FieldLabel(available.isEmpty ? 'New expense' : 'Or add a new one'),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: [LengthLimitingTextInputFormatter(60)],
          onChanged: (_) => setState(() {}),
          style: const TextStyle(fontSize: 20),
          decoration: const InputDecoration(hintText: 'Gym, music, rent'),
        ),
        const FieldLabel('What does it cost?'),
        PriceField(
          controller: _price,
          currency: widget.store.currency,
          onChanged: (_) => setState(() {}),
        ),
        const FieldLabel('How often?'),
        ChoiceRow(
          shares: [for (final (_, _, share) in cycleChoices) share],
          children: [
            for (final (cycle, label, _) in cycleChoices)
              Choice(
                label,
                on: _cycle == cycle,
                onTap: () => setState(() => _cycle = cycle),
              ),
          ],
        ),
        const FieldLabel('When is the next payment?'),
        PickerBox(
          text: fullDate(_date),
          icon: Icons.edit_calendar_outlined,
          onTap: () => unawaited(_pickDate()),
        ),
      ],
    );
  }
}

class _ExistingRow extends StatelessWidget {
  const _ExistingRow({
    required this.item,
    required this.price,
    this.otherCard,
    required this.onAdd,
  });

  final Subscription item;
  final String price;
  final String? otherCard;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      constraints: const BoxConstraints(minHeight: 70),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.line, width: 1.5)),
      ),
      child: Row(
        children: [
          ArtIcon(IconArt.item(item), size: 34, color: c.ink),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  otherCard == null ? price : '$price · On $otherCard',
                  style: TextStyle(fontSize: 14, color: c.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 76,
            child: Choice('Add', on: false, onTap: onAdd),
          ),
        ],
      ),
    );
  }
}
