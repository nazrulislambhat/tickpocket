import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/billing.dart';
import '../../core/blocks.dart';
import '../../core/cards.dart';
import '../../core/dates.dart';
import '../../core/money.dart';
import '../../data/store.dart';
import '../../services/reminders.dart';
import '../blocks/block.dart';
import '../editor_page.dart';
import '../icon_art.dart';
import '../theme.dart';
import 'parts.dart';

/// Quick changes to an expense opened from a card.
class CardExpensePage extends StatefulWidget {
  const CardExpensePage({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
    required this.cardId,
    required this.itemId,
  });

  final AppStore store;
  final Reminders reminders;
  final DateTime today;
  final String cardId;
  final String itemId;

  @override
  State<CardExpensePage> createState() => _CardExpensePageState();
}

class _CardExpensePageState extends State<CardExpensePage> {
  late TextEditingController _price;
  late BillingCycle _cycle;
  late DateTime _date;
  late DateTime _firstDate;
  bool _loaded = false;
  bool _busy = false;

  void _init(Subscription s) {
    if (_loaded) return;
    _loaded = true;
    _price = TextEditingController(
      text: formatEditablePrice(widget.store.currency, s.amountMinor),
    );
    _cycle = s.cycle;
    _date = s.nextOpen(widget.today) ?? s.anchor;
    _firstDate = _date;
  }

  Future<void> _pickDate() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final first = DateTime(2000);
    final last = DateTime(widget.today.year + 20, 12, 31);
    final initial = _date.isBefore(first)
        ? first
        : _date.isAfter(last)
        ? last
        : DateTime(_date.year, _date.month, _date.day);
    final d = await showDatePicker(
      context: context,
      helpText: _cycle == BillingCycle.once ? 'Due on' : 'Next payment',
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (d != null && mounted) setState(() => _date = dateOnly(d));
  }

  @override
  void dispose() {
    if (_loaded) _price.dispose();
    super.dispose();
  }

  Future<void> _save(Subscription old) async {
    final minor = parseMinor(_price.text);
    if (_busy || minor == null) return;
    _busy = true;
    final navigator = Navigator.of(context);
    final moved = _date != _firstDate || _cycle != old.cycle;
    final next = Subscription(
      id: old.id,
      name: old.name,
      amountMinor: minor,
      cycle: _cycle,
      anchor: moved ? _date : old.anchor,
      color: old.color,
      reminders: old.reminders,
      minuteOfDay: old.minuteOfDay,
      note: old.note,
      logo: old.logo,
      askChoice: old.askChoice,
      decision: moved ? Decision.none : old.decision,
      decidedOn: moved ? null : old.decidedOn,
      askOn: moved ? null : old.askOn,
      cardId: old.cardId,
    );
    await widget.store.save(next);
    if (!mounted) return;
    navigator.pop();
  }

  Future<void> _move(Subscription s, List<PayCard> others) async {
    final target = await showModalBottomSheet<PayCard>(
      context: context,
      builder: (sheet) {
        final c = sheet.colors;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const BigTitle('Move to another card', size: 28),
                const SizedBox(height: 14),
                for (final card in others)
                  InkWell(
                    onTap: () => Navigator.pop(sheet, card),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 64),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(color: c.line, width: 1.5),
                        ),
                      ),
                      child: Row(
                        children: [
                          ArtIcon(IconArt.card(card), size: 34, color: c.ink),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              card.name,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (target == null || !mounted) return;
    final navigator = Navigator.of(context);
    await widget.store.putOnCard(s.id, target.id);
    if (!mounted) return;
    navigator.pop();
  }

  Future<void> _takeOff(Subscription s, PayCard card) async {
    if (_busy) return;
    _busy = true;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final accessible = MediaQuery.accessibleNavigationOf(context);
    await widget.store.putOnCard(s.id, null);
    if (!mounted) return;
    navigator.pop();
    showUndoSnack(
      messenger,
      message: '${s.name} taken off ${card.name}.',
      accessible: accessible,
      onUndo: () => widget.store.save(s),
    );
  }

  Future<void> _delete(Subscription s) async {
    if (_busy) return;
    _busy = true;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final accessible = MediaQuery.accessibleNavigationOf(context);
    await widget.store.delete(s.id);
    if (!mounted) return;
    navigator.pop();
    showUndoSnack(
      messenger,
      message: '${s.name} deleted.',
      accessible: accessible,
      onUndo: () => widget.store.save(s),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      final s = widget.store.find(widget.itemId);
      final card = widget.store.findCard(widget.cardId);
      if (s == null || card == null) return const DaysPage(children: []);
      _init(s);
      final c = context.colors;
      final minor = parseMinor(_price.text);
      final others = [
        for (final x in widget.store.cards)
          if (x.id != card.id) x,
      ];
      return DaysPage(
        paint: context.hue(paymentHues(widget.store.items)[s.id]!),
        trailing: LineButton(
          'More options',
          onPressed: () => unawaited(
            Navigator.of(context).pushReplacement<void, void>(
              MaterialPageRoute(
                builder: (_) => EditorPage(
                  store: widget.store,
                  reminders: widget.reminders,
                  today: widget.today,
                  existing: s,
                ),
              ),
            ),
          ),
        ),
        bottom: [
          MainButton(
            minor == null ? 'Check the price' : 'Save',
            onPressed: minor == null || _busy
                ? null
                : () => unawaited(_save(s)),
          ),
        ],
        head: [
          Row(
            children: [
              HeadIcon(IconArt.item(s)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BigTitle(s.name, size: s.name.length > 18 ? 28 : 38),
                    const SizedBox(height: 4),
                    Builder(
                      builder: (context) => Text(
                        'Paid with ${card.name}',
                        style: TextStyle(
                          fontSize: 16,
                          color: context.colors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
        children: [
          const FieldLabel('Price', top: 18),
          PriceField(
            controller: _price,
            currency: widget.store.currency,
            label: 'Price',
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
          FieldLabel(
            _cycle == BillingCycle.once
                ? 'Due on'
                : 'When is the next payment?',
          ),
          PickerBox(
            text: fullDate(_date),
            icon: Icons.edit_calendar_outlined,
            onTap: () => unawaited(_pickDate()),
          ),
          const SizedBox(height: 24),
          if (others.isNotEmpty)
            _ActionRow(
              title: 'Move to another card',
              onTap: () => unawaited(_move(s, others)),
            ),
          _ActionRow(
            title: 'Take it off this card',
            subtitle: 'Stays in TickPocket, not on a card',
            onTap: () => unawaited(_takeOff(s, card)),
          ),
          _ActionRow(
            title: 'Delete ${s.name}',
            subtitle: 'Gone from TickPocket',
            color: c.red,
            onTap: () => unawaited(_delete(s)),
          ),
        ],
      );
    },
  );
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.title,
    this.subtitle,
    this.color,
    required this.onTap,
  });

  final String title;
  final String? subtitle;
  final Color? color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 70),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: c.line, width: 1.5)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: color ?? c.ink,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle!,
                        style: TextStyle(fontSize: 15, color: c.muted),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: color ?? c.muted),
            ],
          ),
        ),
      ),
    );
  }
}
