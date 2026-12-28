import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/billing.dart';
import '../../core/cards.dart';
import '../../core/dates.dart';
import '../../core/money.dart';
import '../../core/things.dart';
import '../../data/store.dart';
import '../../services/reminders.dart';
import '../editor_page.dart';
import '../icon_art.dart';
import '../theme.dart';
import 'icons_page.dart';
import 'parts.dart';

/// The price and date of one payment. Closes with true once it is saved.
class FormPage extends StatefulWidget {
  const FormPage({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
    required this.name,
    this.logo = '',
    this.step,
    this.next,
    this.existing,
  });

  final AppStore store;
  final Reminders reminders;
  final DateTime today;
  final String name;
  final String logo;

  /// "1 of 3", and what comes after this one.
  final String? step, next;
  final Subscription? existing;

  @override
  State<FormPage> createState() => _FormPageState();
}

class _FormPageState extends State<FormPage> {
  late final _old = widget.existing;
  late final _price = TextEditingController(
    text: formatEditablePrice(widget.store.currency, _old?.amountMinor ?? 0),
  );
  late BillingCycle _cycle = _old?.cycle ?? BillingCycle.monthly;
  late DateTime _date =
      _old?.nextOpen(widget.today) ??
      _old?.anchor ??
      widget.today.add(const Duration(days: 30));
  late final DateTime _firstDate = _date;
  late Ask _ask = _old?.ask ?? Things.instance.askFor(widget.name);
  late String _logo = _old?.logo ?? widget.logo;
  late String? _cardId = _old?.cardId;
  bool _allCards = false;
  bool _busy = false;

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  Future<void> _pickIcon() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final logo = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => IconsPage(name: widget.name, logo: _logo),
      ),
    );
    if (logo != null && mounted) setState(() => _logo = logo);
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

  Future<void> _save() async {
    final minor = parseMinor(_price.text);
    if (_busy || minor == null) return;
    _busy = true;
    final navigator = Navigator.of(context);
    final old = _old;
    final moved = old == null || _date != _firstDate || _cycle != old.cycle;
    // The date they first gave stays the anchor, so the 31st stays the 31st.
    final s = Subscription(
      id: old?.id ?? AppStore.newId(),
      name: widget.name,
      amountMinor: minor,
      cycle: _cycle,
      anchor: moved ? _date : old.anchor,
      color: old?.color ?? neutralTile,
      reminders:
          old?.reminders ?? [if (_cycle == BillingCycle.yearly) 10080, 2880, 0],
      minuteOfDay: old?.minuteOfDay ?? widget.reminders.style.usualMinute,
      note: old?.note ?? '',
      logo: _logo,
      // Only kept when it differs from what the name suggests.
      askChoice: _ask == Things.instance.askFor(widget.name) ? null : _ask,
      decision: moved ? Decision.none : old.decision,
      decidedOn: moved ? null : old.decidedOn,
      askOn: moved ? null : old.askOn,
      cardId: _cardId,
    );
    await widget.store.save(s);
    navigator.pop(true);
  }

  String get _when {
    final n = _date.difference(widget.today).inDays;
    if (n < 0) return 'That was ${-n == 1 ? 'yesterday' : '${-n} days ago'}.';
    final day = switch (n) {
      0 => 'That’s today.',
      1 => 'That’s tomorrow.',
      _ => 'That’s in $n days.',
    };
    // How often to remind is chosen on its own page once it is saved.
    if (_old != null) return day;
    return '$day We’ll remind you ${n > 2 ? '2 days before' : 'on the day'}.';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final minor = parseMinor(_price.text);
    final next = widget.next;
    return DaysPage(
      trailing: _old != null
          ? LineButton(
              'More options',
              onPressed: () => unawaited(
                Navigator.of(context).pushReplacement<void, bool>(
                  MaterialPageRoute(
                    builder: (_) => EditorPage(
                      store: widget.store,
                      reminders: widget.reminders,
                      today: widget.today,
                      existing: _old,
                    ),
                  ),
                ),
              ),
            )
          : widget.step == null
          ? null
          : Text(
              widget.step!,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500),
            ),
      bottom: [
        MainButton(
          minor == null
              ? 'Check the price'
              : _old != null
              ? 'Save'
              : minor == 0
              ? 'Add without a price'
              : next == null
              ? 'Save'
              : 'Next: $next',
          onPressed: minor == null ? null : () => unawaited(_save()),
        ),
      ],
      children: [
        Row(
          children: [
            Semantics(
              button: true,
              label: 'Change the icon',
              excludeSemantics: true,
              onTap: _pickIcon,
              child: Material(
                color: c.accent,
                borderRadius: BorderRadius.circular(22),
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: _pickIcon,
                  child: SizedBox.square(
                    dimension: 72,
                    child: Center(
                      child: ArtIcon(
                        IconArt.of(_logo, widget.name),
                        size: 50,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BigTitle(
                    widget.name,
                    size: widget.name.length > 22
                        ? 24
                        : widget.name.length > 12
                        ? 30
                        : 42,
                  ),
                  Transform.translate(
                    offset: const Offset(-8, 0),
                    child: LineButton('Change the icon', onPressed: _pickIcon),
                  ),
                ],
              ),
            ),
          ],
        ),
        const FieldLabel('What does it cost?', top: 14),
        PriceField(
          controller: _price,
          currency: widget.store.currency,
          autofocus: _old == null,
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
        const FieldLabel('What should we ask you?'),
        ChoiceRow(
          children: [
            for (final (ask, label) in const [
              (Ask.keep, 'Keep or cancel?'),
              (Ask.pay, 'Have you paid?'),
            ])
              Choice(
                label,
                on: _ask == ask,
                onTap: () => setState(() => _ask = ask),
              ),
          ],
        ),
        if (widget.store.cards.isNotEmpty) ..._cardSection(widget.store.cards),
        const SizedBox(height: 12),
        Text(_when, style: const TextStyle(fontSize: 16, height: 1.4)),
      ],
    );
  }

  List<Widget> _cardSection(List<PayCard> cards) {
    final visible = _allCards
        ? cards
        : [
            ...cards.take(3),
            for (final x in cards.skip(3))
              if (x.id == _cardId) x,
          ];
    final rest = cards.length - visible.length;
    return [
      const FieldLabel('What do you pay with?'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          Choice(
            'Not a card',
            on: _cardId == null,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            onTap: () => setState(() => _cardId = null),
          ),
          for (final card in visible)
            Choice(
              card.name,
              on: _cardId == card.id,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              onTap: () => setState(() => _cardId = card.id),
            ),
        ],
      ),
      if (rest > 0)
        Align(
          alignment: Alignment.centerLeft,
          child: LineButton(
            '$rest more',
            onPressed: () => setState(() => _allCards = true),
          ),
        ),
    ];
  }
}
