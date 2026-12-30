import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/billing.dart';
import '../../core/cards.dart';
import '../../core/dates.dart';
import '../../core/money.dart';
import '../../data/store.dart';
import '../../services/reminders.dart';
import '../icon_art.dart';
import '../theme.dart';
import 'card_add_expense_page.dart';
import 'card_expense_page.dart';
import 'card_form_page.dart';
import 'check_page.dart';
import 'parts.dart';
import 'words.dart';

String cardPlanStatus(CardMonth cm, Currency currency) {
  final diff = cm.differenceMinor;
  return !cm.hasPlan
      ? 'No plan this month yet.'
      : cm.last == null
      ? 'Planned ${currency.format(cm.plannedMinor)} this month.'
      : diff > 0
      ? '${currency.format(diff)} over the ${currency.format(cm.plannedMinor)} you planned.'
      : diff < 0
      ? '${currency.format(-diff)} under the ${currency.format(cm.plannedMinor)} you planned.'
      : 'Just as planned (${currency.format(cm.plannedMinor)}).';
}

/// One-line summary of a card's open statement cycle and due date, or null.
String? cardStatementLine(CardMonth cm) {
  final w = cm.statement;
  if (w == null) return null;
  final range =
      'Statement ${w.start.day} ${shortMonth(w.start.month)} – '
      '${w.close.day} ${shortMonth(w.close.month)}';
  final due = w.due;
  if (due == null) return range;
  return '$range · Due ${due.day} ${shortMonth(due.month)}';
}

/// One card: what is on it, what was planned, its totals this month, and its
/// expenses.
class CardPage extends StatelessWidget {
  const CardPage({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
    required this.id,
  });

  final AppStore store;
  final Reminders reminders;
  final DateTime today;
  final String id;

  Future<void> _edit(BuildContext context, PayCard card) async {
    final navigator = Navigator.of(context);
    final res = await navigator.push<Object?>(
      MaterialPageRoute(
        builder: (_) => CardFormPage(
          store: store,
          reminders: reminders,
          today: today,
          existing: card,
        ),
      ),
    );
    if (res is DeletedCard && context.mounted) {
      navigator.pop();
    }
  }

  Future<void> _addExpense(BuildContext context, PayCard card) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => CardAddExpensePage(
            store: store,
            reminders: reminders,
            today: today,
            card: card,
          ),
        ),
      );

  Future<void> _changeTotal(BuildContext context, PayCard card) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => CheckPage(
            store: store,
            reminders: reminders,
            today: today,
            cardIds: [card.id],
            singleCard: true,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final cm = store.month(today).of(id);
      if (cm == null) return const DaysPage(children: []);
      final c = context.colors;
      final card = cm.card;
      final currency = store.currency;
      final byId = <String, int>{};
      for (final p in cm.payments) {
        byId[p.sub.id] = (byId[p.sub.id] ?? 0) + p.sub.amountMinor;
      }
      final due = [
        for (final s in cm.items)
          if (byId.containsKey(s.id)) s,
      ];
      final later = [
        for (final s in cm.items)
          if (!byId.containsKey(s.id)) s,
      ];
      final ordered = [...due, ...later];
      final status = cardPlanStatus(cm, currency);

      return DaysPage(
        trailing: LineButton(
          'Edit card',
          onPressed: () => unawaited(_edit(context, card)),
        ),
        bottom: [
          ChoiceRow(
            children: [
              MainButton(
                'Change the total',
                outline: c.ink,
                height: 64,
                size: 18,
                onPressed: () => unawaited(_changeTotal(context, card)),
              ),
              MainButton(
                'Add an expense',
                height: 64,
                size: 18,
                onPressed: () => unawaited(_addExpense(context, card)),
              ),
            ],
          ),
        ],
        children: [
          Row(
            children: [
              ArtIcon(IconArt.card(card), size: 52, color: c.ink),
              const SizedBox(width: 14),
              Expanded(
                child: BigTitle(card.name, size: card.name.length > 18 ? 30 : 38),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Semantics(
            label: currency.format(cm.amountMinor),
            excludeSemantics: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                currency.format(cm.amountMinor),
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: 60,
                  height: 1,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -3.2,
                  color: cm.overMinor > 0 && cm.hasPlan ? c.red : c.ink,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            status,
            style: TextStyle(
              fontSize: 17,
              height: 1.4,
              color: cm.overMinor > 0 && cm.hasPlan ? c.red : c.muted,
            ),
          ),
          if (cardStatementLine(cm) case final line?) ...[
            const SizedBox(height: 6),
            Text(
              line,
              style: TextStyle(fontSize: 15, height: 1.4, color: c.muted),
            ),
          ],
          if (cm.firstMonth) ...[
            const SizedBox(height: 6),
            Text(
              'The plan may be low this month, because the card is new.',
              style: TextStyle(fontSize: 15, height: 1.4, color: c.muted),
            ),
          ],
          if (cm.checks.isNotEmpty) ...[
            const FieldLabel('Your totals'),
            CardTotalsChart(
              checks: cm.checks,
              plannedMinor: cm.plannedMinor,
              overNewest: cm.overMinor > 0 && cm.hasPlan,
              currency: currency,
              today: today,
            ),
          ],
          Padding(
            padding: const EdgeInsets.only(top: 22, bottom: 10),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Paid with this card',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  currency.format(cm.plannedMinor),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (ordered.isEmpty)
            Text(
              'No expenses on this card yet.',
              style: TextStyle(fontSize: 16, color: c.muted),
            )
          else
            for (final s in ordered)
              _ExpenseRow(
                item: s,
                monthAmount: byId[s.id] == null
                    ? (s.amountMinor > 0 ? currency.format(s.amountMinor) : null)
                    : currency.format(byId[s.id]!),
                thisMonth: byId.containsKey(s.id),
                subtitle: () {
                  final nextDate = s.nextOpen(today);
                  final base = byId[s.id] != null
                      ? priceEvery(s, currency)
                      : switch (nextDate) {
                          final next? => 'Next ${shortDate(next, today)}',
                          null => priceEvery(s, currency),
                        };
                  final due = nextDate == null
                      ? null
                      : billDueDateFor(card, nextDate);
                  if (due == null) return base;
                  return '$base · ${due.day} ${shortMonth(due.month)} bill';
                }(),
                onTap: () => unawaited(
                  Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => CardExpensePage(
                        store: store,
                        reminders: reminders,
                        today: today,
                        cardId: card.id,
                        itemId: s.id,
                      ),
                    ),
                  ),
                ),
              ),
        ],
      );
    },
  );
}

class CardTotalsChart extends StatelessWidget {
  const CardTotalsChart({
    super.key,
    required this.checks,
    required this.plannedMinor,
    required this.overNewest,
    required this.currency,
    required this.today,
  });

  final List<CardCheck> checks;
  final int plannedMinor;
  final bool overNewest;
  final Currency currency;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    var peak = plannedMinor;
    for (final x in checks) {
      peak = max(peak, x.amountMinor);
    }
    if (peak <= 0) peak = 1;

    final bars = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (i, x) in checks.indexed)
          () {
            final newest = i == checks.length - 1;
            final barColor = newest
                ? (overNewest ? c.red : c.ink)
                : c.muted.withValues(alpha: 0.45);
            final h = max(8.0, 90.0 * (x.amountMinor / peak));
            final label =
                '${currency.format(x.amountMinor)} on ${shortDate(x.day, today)}';
            return Semantics(
              label: label,
              excludeSemantics: true,
              child: Container(
                width: 82,
                padding: const EdgeInsets.only(right: 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        currency.format(x.amountMinor),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: newest
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: newest && overNewest ? c.red : c.ink,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      height: h,
                      decoration: BoxDecoration(
                        color: barColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${x.day.day} ${shortMonth(x.day.month)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: c.muted),
                    ),
                  ],
                ),
              ),
            );
          }(),
      ],
    );

    if (checks.length > 5) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        child: bars,
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: bars,
    );
  }
}

class _ExpenseRow extends StatelessWidget {
  const _ExpenseRow({
    required this.item,
    required this.subtitle,
    this.monthAmount,
    this.thisMonth = true,
    required this.onTap,
  });

  final Subscription item;
  final String subtitle;
  final String? monthAmount;
  final bool thisMonth;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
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
              ArtIcon(IconArt.item(item), size: 36, color: c.ink),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        decoration: item.cancelled
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 14, color: c.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                monthAmount ?? '—',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w500,
                  color: monthAmount == null || !thisMonth ? c.muted : c.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
