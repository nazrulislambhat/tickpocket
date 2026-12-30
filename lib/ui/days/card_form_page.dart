import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/billing.dart';
import '../../core/blocks.dart';
import '../../core/cards.dart';
import '../../core/dates.dart';
import '../../data/store.dart';
import '../../services/logos.dart';
import '../../services/reminders.dart';
import '../card_art.dart';
import '../icon_art.dart';
import '../blocks/block.dart';
import '../theme.dart';
import 'card_delete_page.dart';
import 'icons_page.dart';
import 'parts.dart';
import 'words.dart';

/// Add or edit a credit card. Returns the saved [PayCard], a [DeletedCard] when
/// deleted, or null when backed out.
class CardFormPage extends StatefulWidget {
  const CardFormPage({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
    this.existing,
  });

  final AppStore store;
  final Reminders reminders;
  final DateTime today;
  final PayCard? existing;

  @override
  State<CardFormPage> createState() => _CardFormPageState();
}

class _CardFormPageState extends State<CardFormPage> {
  late final _old = widget.existing;
  late final _name = TextEditingController(text: _old?.name);
  late String _logo = _old?.logo ?? '';
  late bool _askSunday = _old?.askSunday ?? true;
  late int _sundayMinute = widget.reminders.style.sundayMinute;
  late int? _statementDay = _old?.statementDay;
  late int? _dueDay = _old?.dueDay;
  final Set<String> _picked = {};
  bool _showAll = false;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickIcon() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final name = _name.text.trim();
    final logo = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => IconsPage(
          name: name.isEmpty ? 'Credit card' : name,
          logo: _logo.isEmpty ? LogoRef.icon('credit-card') : _logo,
          showCards: true,
        ),
      ),
    );
    if (logo != null && mounted) setState(() => _logo = logo);
  }

  Future<void> _pickTime() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final t = await showTimePicker(
      context: context,
      helpText: 'Sunday check',
      initialTime: TimeOfDay(
        hour: _sundayMinute ~/ 60,
        minute: _sundayMinute % 60,
      ),
    );
    if (t != null && mounted) {
      setState(() => _sundayMinute = t.hour * 60 + t.minute);
    }
  }

  Future<void> _pickDay({
    required String title,
    required int? current,
    required ValueChanged<int?> onPicked,
  }) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showModalBottomSheet<int?>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  ListTile(
                    title: const Text('Not set'),
                    selected: current == null,
                    onTap: () => Navigator.pop(sheet, -1),
                  ),
                  for (var day = 1; day <= 31; day++)
                    ListTile(
                      title: Text(ordinal(day)),
                      selected: current == day,
                      onTap: () => Navigator.pop(sheet, day),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => onPicked(picked == -1 ? null : picked));
  }

  Future<void> _toggleItem(Subscription s) async {
    if (_picked.contains(s.id)) {
      setState(() => _picked.remove(s.id));
      return;
    }
    final other = widget.store.findCard(s.cardId);
    if (other != null) {
      final ok = await confirmMoveCard(
        context,
        itemName: s.name,
        fromCard: other.name,
        toCard: _name.text.trim(),
      );
      if (!ok || !mounted) return;
    }
    setState(() => _picked.add(s.id));
  }

  Future<void> _save() async {
    final trimmed = _name.text.trim();
    if (_busy || trimmed.isEmpty) return;
    _busy = true;
    final navigator = Navigator.of(context);
    final wasEmpty = widget.store.cards.isEmpty;
    final card = PayCard(
      id: _old?.id ?? AppStore.newId(),
      name: trimmed,
      logo: _logo,
      askSunday: _askSunday,
      statementDay: _statementDay,
      dueDay: _statementDay == null ? null : _dueDay,
      addedOn: _old?.addedOn ?? widget.today,
    );
    if (_old == null) {
      await widget.store.saveCard(card, items: _picked);
    } else {
      await widget.store.saveCard(card);
    }
    if (!kIsWeb && _sundayMinute != widget.reminders.style.sundayMinute) {
      await widget.reminders.setStyle(
        widget.reminders.style.copyWith(sundayMinute: _sundayMinute),
      );
    }
    if (_old == null && wasEmpty) {
      unawaited(widget.reminders.askIfNeeded());
    }
    if (!mounted) return;
    navigator.pop(card);
  }

  Future<void> _delete() async {
    final old = _old;
    if (old == null || _busy) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final accessible = MediaQuery.accessibleNavigationOf(context);
    final gone = await navigator.push<DeletedCard>(
      MaterialPageRoute(
        builder: (_) => CardDeletePage(store: widget.store, card: old),
      ),
    );
    if (gone == null || !mounted) return;
    navigator.pop(gone);
    showUndoSnack(
      messenger,
      message: '${gone.name} deleted.',
      accessible: accessible,
      onUndo: () => widget.store.putBack(gone),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final trimmed = _name.text.trim();
    final preview = PayCard(
      id: _old?.id ?? '',
      name: trimmed,
      logo: _logo,
      statementDay: _statementDay,
      dueDay: _statementDay == null ? null : _dueDay,
      addedOn: _old?.addedOn ?? widget.today,
    );
    final previewArt = IconArt.card(preview);
    final matchedDesign = previewArt is CardMockupArt
        ? previewArt.design
        : null;
    final available = _old != null
        ? const <Subscription>[]
        : [
            for (final s in widget.store.items)
              if (!s.cancelled) s,
          ];
    final shown = _showAll ? available : available.take(5).toList();
    final remaining = available.length - shown.length;
    final cm = _old == null
        ? null
        : widget.store.month(widget.today).of(_old.id);
    final expenseCount = cm?.items.length ?? 0;
    final expenseSummary = expenseCount == 0
        ? 'None yet'
        : '$expenseCount ${expenseCount == 1 ? 'expense' : 'expenses'}, '
              '${widget.store.currency.format(cm!.plannedMinor)}';
    final time = TimeOfDay(
      hour: _sundayMinute ~/ 60,
      minute: _sundayMinute % 60,
    );
    return DaysPage(
      paint: context.hue(
        cardHues(widget.store.cards)[_old?.id] ?? BlockHue.blue,
      ),
      bottom: [
        MainButton(
          trimmed.isEmpty ? 'Give it a name' : 'Save',
          onPressed: _busy || trimmed.isEmpty ? null : () => unawaited(_save()),
        ),
        if (_old != null)
          LineButton(
            'Delete this card',
            color: c.red,
            onPressed: () => unawaited(_delete()),
          ),
      ],
      head: [
        Row(
          children: [
            switch (previewArt) {
              final CardMockupArt mockup when !context.blocks => Semantics(
                button: true,
                label: 'Change the icon',
                excludeSemantics: true,
                onTap: _pickIcon,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _pickIcon,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: CardMockup(design: mockup.design, width: 96),
                  ),
                ),
              ),
              _ => HeadIcon(
                context.blocks ? cardIcon(preview) : previewArt,
                onTap: _pickIcon,
              ),
            },
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BigTitle(_old == null ? 'Add a card' : 'Edit card', size: 38),
                  Transform.translate(
                    offset: const Offset(-8, 0),
                    child: LineButton('Change the icon', onPressed: _pickIcon),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
      children: [
        const FieldLabel('Name', top: 18),
        Semantics(
          label: 'Name',
          child: TextField(
            controller: _name,
            autofocus: _old == null,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [LengthLimitingTextInputFormatter(60)],
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 20),
            decoration: const InputDecoration(hintText: 'Blue card'),
          ),
        ),
        if (matchedDesign != null && !context.blocks)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Look: ${matchedDesign.label}',
              style: TextStyle(fontSize: 14, color: c.muted),
            ),
          ),
        if (_old == null) ...[
          const FieldLabel('What do you pay with it?'),
          if (available.isEmpty)
            Text(
              'No expenses added yet.',
              style: TextStyle(fontSize: 16, color: c.muted),
            )
          else ...[
            for (final s in shown)
              _PickItemRow(
                item: s,
                price: priceEvery(s, widget.store.currency),
                otherCard: widget.store.findCard(s.cardId)?.name,
                on: _picked.contains(s.id),
                onTap: () => unawaited(_toggleItem(s)),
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
          const SizedBox(height: 10),
          Text(
            'We add these up, so you know when a card goes over.',
            style: TextStyle(fontSize: 15, height: 1.4, color: c.muted),
          ),
        ] else ...[
          const SizedBox(height: 22),
          MergeSemantics(
            child: Container(
              constraints: const BoxConstraints(minHeight: 58),
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: c.line, width: 1.5),
                  bottom: BorderSide(color: c.line, width: 1.5),
                ),
              ),
              child: Row(
                children: [
                  const Text(
                    'Expenses on it',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      expenseSummary,
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 16, color: c.muted),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const FieldLabel('Ask about it every Sunday?'),
        ChoiceRow(
          children: [
            Choice(
              'Yes',
              on: _askSunday,
              onTap: () => setState(() => _askSunday = true),
            ),
            Choice(
              'No',
              on: !_askSunday,
              onTap: () => setState(() => _askSunday = false),
            ),
          ],
        ),
        if (!kIsWeb && _askSunday) ...[
          const FieldLabel('At what time?'),
          PickerBox(
            text: time.format(context),
            icon: Icons.schedule_outlined,
            onTap: () => unawaited(_pickTime()),
          ),
        ],
        const FieldLabel('Statement closes on'),
        PickerBox(
          text: _statementDay == null ? 'Not set' : ordinal(_statementDay!),
          icon: Icons.event_outlined,
          onTap: () => unawaited(
            _pickDay(
              title: 'Statement closes on',
              current: _statementDay,
              onPicked: (d) {
                _statementDay = d;
                if (d == null) _dueDay = null;
              },
            ),
          ),
        ),
        if (_statementDay != null) ...[
          const FieldLabel('Bill due on'),
          PickerBox(
            text: _dueDay == null ? 'Not set' : ordinal(_dueDay!),
            icon: Icons.calendar_today_outlined,
            onTap: () => unawaited(
              _pickDay(
                title: 'Bill due on',
                current: _dueDay,
                onPicked: (d) => _dueDay = d,
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Text(
          'Optional. Shows which bill each renewal lands on, and reminds you '
          '3 days before it is due.',
          style: TextStyle(fontSize: 14, height: 1.4, color: c.muted),
        ),
      ],
    );
  }
}

class _PickItemRow extends StatelessWidget {
  const _PickItemRow({
    required this.item,
    required this.price,
    this.otherCard,
    required this.on,
    required this.onTap,
  });

  final Subscription item;
  final String price;
  final String? otherCard;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      checked: on,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 62),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: c.line, width: 1.5)),
          ),
          child: Row(
            children: [
              ArtIcon(IconArt.item(item), size: 32, color: c.ink),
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
              const SizedBox(width: 12),
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? c.accent : null,
                  border: Border.all(color: on ? c.accent : c.ink, width: 2.5),
                ),
                child: on ? Tick(size: 16, color: c.onAccent) : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
