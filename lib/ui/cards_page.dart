import 'dart:async';

import 'package:flutter/material.dart';

import '../core/billing.dart';
import '../core/cards.dart';
import '../core/dates.dart';
import '../data/store.dart';
import '../services/reminders.dart';
import 'days/card_add_expense_page.dart';
import 'days/card_delete_page.dart';
import 'days/card_expense_page.dart';
import 'days/card_form_page.dart';
import 'days/card_page.dart';
import 'days/check_page.dart';
import 'days/month_page.dart';
import 'days/parts.dart' hide BigTitle;
import 'days/words.dart';
import 'fit_width.dart';
import 'icon_art.dart';
import 'items_table.dart' show BigTitle;
import 'renewal_row.dart' show openEditor;
import 'theme.dart';
import 'top_nav.dart' show isRoomy, isWide, pageWidth;

/// Opens a card sub-page in a centered dialog on computers, expanding smoothly
/// to full screen if resized narrow.
Future<T?> openCardDialog<T>(BuildContext context, Widget page) =>
    showDialog<T>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        final wide = isWide(context);
        return Dialog(
          clipBehavior: Clip.antiAlias,
          insetPadding: wide ? const EdgeInsets.all(24) : EdgeInsets.zero,
          child: ConstrainedBox(
            constraints: wide
                ? const BoxConstraints(maxWidth: 520, maxHeight: 740)
                : const BoxConstraints(),
            child: page,
          ),
        );
      },
    );

/// Wide layout for Cards: This month on the left, chosen card on the right.
class CardsPage extends StatefulWidget {
  const CardsPage({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
    required this.onAddCard,
  });

  final AppStore store;
  final Reminders reminders;
  final DateTime today;
  final VoidCallback onAddCard;

  @override
  State<CardsPage> createState() => _CardsPageState();
}

class _CardsPageState extends State<CardsPage> {
  String? _selectedId;

  Future<void> _edit(PayCard card) async {
    final messenger = ScaffoldMessenger.of(context);
    final accessible = MediaQuery.accessibleNavigationOf(context);
    final res = await openCardDialog<Object?>(
      context,
      CardFormPage(
        store: widget.store,
        reminders: widget.reminders,
        today: widget.today,
        existing: card,
      ),
    );
    if (res is DeletedCard && mounted) {
      showUndoSnack(
        messenger,
        message: '${res.name} deleted.',
        accessible: accessible,
        onUndo: () => widget.store.putBack(res),
      );
    }
  }

  Future<void> _delete(PayCard card) async {
    final messenger = ScaffoldMessenger.of(context);
    final accessible = MediaQuery.accessibleNavigationOf(context);
    final gone = await openCardDialog<DeletedCard?>(
      context,
      CardDeletePage(store: widget.store, card: card),
    );
    if (gone != null && mounted) {
      showUndoSnack(
        messenger,
        message: '${gone.name} deleted.',
        accessible: accessible,
        onUndo: () => widget.store.putBack(gone),
      );
    }
  }

  Future<void> _addExpense(PayCard card) => openCardDialog<void>(
    context,
    CardAddExpensePage(
      store: widget.store,
      reminders: widget.reminders,
      today: widget.today,
      card: card,
    ),
  );

  Future<void> _editExpense(PayCard card, Subscription s) =>
      openCardDialog<void>(
        context,
        CardExpensePage(
          store: widget.store,
          reminders: widget.reminders,
          today: widget.today,
          cardId: card.id,
          itemId: s.id,
        ),
      );

  Future<void> _changeTotal(PayCard card) => openCardCheck(
    context,
    store: widget.store,
    reminders: widget.reminders,
    today: widget.today,
    cardIds: [card.id],
    singleCard: true,
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      final c = context.colors;
      final store = widget.store;
      final currency = store.currency;
      final plan = store.month(widget.today);
      final cards = sortedCardsOf(plan);
      final loose = groupedLooseOf(plan);
      final selected =
          cards.where((cm) => cm.card.id == _selectedId).firstOrNull ??
          cards.firstOrNull;
      final month = monthName(widget.today.month);
      final note = monthHeadlineNote(plan, currency, widget.today);

      return Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: pageWidth),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(40, 14, 40, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.only(bottom: 40),
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Semantics(
                                    label:
                                        '${currency.format(plan.dueMinor)} due in $month',
                                    header: true,
                                    excludeSemantics: true,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        currency.format(plan.dueMinor),
                                        style: TextStyle(
                                          fontSize: 54,
                                          height: 1.05,
                                          letterSpacing: -2.6,
                                          fontWeight: FontWeight.w600,
                                          color: c.ink,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  Text(
                                    'due in $month',
                                    style: TextStyle(
                                      fontSize: 22,
                                      letterSpacing: -0.6,
                                      fontWeight: FontWeight.w600,
                                      color: c.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 48),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                ),
                              ),
                              onPressed: widget.onAddCard,
                              child: const Text('Add a card'),
                            ),
                          ],
                        ),
                        if (note.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            note,
                            style: TextStyle(
                              fontSize: 16,
                              height: 1.4,
                              color: c.muted,
                            ),
                          ),
                        ],
                        if (cards.isNotEmpty) ...[
                          _GroupHead(
                            title: 'Cards',
                            total: currency.format(plan.cardsMinor),
                          ),
                          for (final cm in cards)
                            () {
                              final (status, over) = cardStatusOf(cm, currency);
                              final on = selected?.card.id == cm.card.id;
                              return _LeftRow(
                                icon: ArtIcon(
                                  IconArt.card(cm.card),
                                  size: 36,
                                  color: over ? c.red : c.ink,
                                ),
                                title: cm.card.name,
                                subtitle: status,
                                subtitleColor: over ? c.red : c.muted,
                                boldSubtitle: over,
                                amount: currency.format(cm.amountMinor),
                                selected: on,
                                onTap: () =>
                                    setState(() => _selectedId = cm.card.id),
                              );
                            }(),
                        ],
                        if (loose.isNotEmpty) ...[
                          _GroupHead(
                            title: 'Everything else',
                            total: currency.format(plan.looseMinor),
                          ),
                          for (final entry in loose)
                            _LeftRow(
                              icon: ArtIcon(
                                IconArt.item(entry.sub),
                                size: 36,
                                color: c.ink,
                              ),
                              title: entry.sub.name,
                              subtitle: entry.count > 1
                                  ? '${entry.count} payments'
                                  : priceEvery(entry.sub, currency),
                              subtitleColor: c.muted,
                              amount: currency.format(entry.total),
                              selected: false,
                              onTap: () => unawaited(
                                openEditor(
                                  context,
                                  store: store,
                                  reminders: widget.reminders,
                                  today: widget.today,
                                  existing: entry.sub,
                                ),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 36),
                  SizedBox(
                    width: isRoomy(context) ? 430 : 360,
                    child: selected == null
                        ? null
                        : Padding(
                            padding: const EdgeInsets.only(bottom: 34),
                            child: _CardDetails(
                              cm: selected,
                              store: store,
                              today: widget.today,
                              onEdit: () => unawaited(_edit(selected.card)),
                              onDelete: () => unawaited(_delete(selected.card)),
                              onAddExpense: () =>
                                  unawaited(_addExpense(selected.card)),
                              onChangeTotal: () =>
                                  unawaited(_changeTotal(selected.card)),
                              onExpenseTap: (s) =>
                                  unawaited(_editExpense(selected.card, s)),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _GroupHead extends StatelessWidget {
  const _GroupHead({required this.title, required this.total});
  final String title;
  final String total;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 26, 16, 6),
      child: Semantics(
        header: true,
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: c.muted,
                ),
              ),
            ),
            Text(
              total,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: c.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LeftRow extends StatelessWidget {
  const _LeftRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.subtitleColor,
    this.boldSubtitle = false,
    required this.amount,
    required this.selected,
    required this.onTap,
  });

  final Widget icon;
  final String title;
  final String subtitle;
  final Color subtitleColor;
  final bool boldSubtitle;
  final String amount;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? c.paper : Colors.transparent,
          borderRadius: BorderRadius.circular(selected ? 16 : 0),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 68),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: selected ? Colors.transparent : c.line,
                  ),
                ),
              ),
              child: Row(
                children: [
                  icon,
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: c.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: boldSubtitle
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: subtitleColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  FitWidth(
                    child: Text(
                      amount,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: c.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardDetails extends StatelessWidget {
  const _CardDetails({
    required this.cm,
    required this.store,
    required this.today,
    required this.onEdit,
    required this.onDelete,
    required this.onAddExpense,
    required this.onChangeTotal,
    required this.onExpenseTap,
  });

  final CardMonth cm;
  final AppStore store;
  final DateTime today;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onAddExpense;
  final VoidCallback onChangeTotal;
  final ValueChanged<Subscription> onExpenseTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final card = cm.card;
    final currency = store.currency;
    final byId = <String, int>{};
    for (final p in cm.payments) {
      byId[p.sub.id] = (byId[p.sub.id] ?? 0) + p.sub.amountMinor;
    }
    final ordered = [
      for (final s in cm.items)
        if (byId.containsKey(s.id)) s,
      for (final s in cm.items)
        if (!byId.containsKey(s.id)) s,
    ];
    final over = cm.overMinor > 0 && cm.hasPlan;

    return Material(
      color: c.paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: c.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        key: ValueKey(card.id),
        primary: false,
        padding: const EdgeInsets.all(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ArtIcon(IconArt.card(card), size: 56, color: c.ink),
                const Spacer(),
                TextButton(
                  style: TextButton.styleFrom(
                    backgroundColor: c.background,
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                  onPressed: onEdit,
                  child: const Text('Edit'),
                ),
                const SizedBox(width: 8),
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: c.red,
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: onDelete,
                  child: const Text('Delete'),
                ),
              ],
            ),
            const SizedBox(height: 18),
            BigTitle(card.name),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                currency.format(cm.amountMinor),
                style: TextStyle(
                  fontSize: 46,
                  height: 1.05,
                  letterSpacing: -2.2,
                  fontWeight: FontWeight.w600,
                  color: over ? c.red : c.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              cardPlanStatus(cm, currency),
              style: TextStyle(
                fontSize: 16,
                height: 1.4,
                color: over ? c.red : c.muted,
              ),
            ),
            if (cm.firstMonth) ...[
              const SizedBox(height: 6),
              Text(
                'The plan may be low this month, because the card is new.',
                style: TextStyle(fontSize: 14, height: 1.4, color: c.muted),
              ),
            ],
            if (cm.checks.isNotEmpty) ...[
              const SizedBox(height: 22),
              Text(
                'Your totals',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: c.muted,
                ),
              ),
              const SizedBox(height: 10),
              CardTotalsChart(
                checks: cm.checks,
                plannedMinor: cm.plannedMinor,
                overNewest: over,
                currency: currency,
                today: today,
              ),
            ],
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                    onPressed: onChangeTotal,
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Change the total'),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                    onPressed: onAddExpense,
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Add an expense'),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.only(top: 18),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.line)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Paid with this card',
                          style: TextStyle(fontSize: 15, color: c.muted),
                        ),
                      ),
                      Text(
                        currency.format(cm.plannedMinor),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (ordered.isEmpty)
                    Text(
                      'No expenses on this card yet.',
                      style: TextStyle(fontSize: 15, color: c.muted),
                    )
                  else
                    for (final s in ordered)
                      InkWell(
                        onTap: () => onExpenseTap(s),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 58),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            border: Border(top: BorderSide(color: c.line)),
                          ),
                          child: Row(
                            children: [
                              ArtIcon(IconArt.item(s), size: 30, color: c.ink),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: c.ink,
                                      ),
                                    ),
                                    Text(
                                      byId[s.id] != null
                                          ? priceEvery(s, currency)
                                          : switch (s.nextOpen(today)) {
                                              final next? =>
                                                'Next ${shortDate(next, today)}',
                                              null => priceEvery(s, currency),
                                            },
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: c.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                byId[s.id] != null
                                    ? currency.format(byId[s.id]!)
                                    : s.amountMinor > 0
                                    ? currency.format(s.amountMinor)
                                    : '—',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: byId[s.id] == null ? c.muted : c.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
