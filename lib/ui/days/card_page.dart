import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/billing.dart';
import '../../core/cards.dart';
import '../../data/store.dart';
import '../../services/reminders.dart';
import '../icon_art.dart';
import '../theme.dart';
import 'card_add_expense_page.dart';
import 'card_expense_page.dart';
import 'card_form_page.dart';
import 'parts.dart';
import 'words.dart';

/// One card: what is on it, what was planned, and its expenses.
/// Finished in phase 4 with the totals chart and single-card check.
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
      final diff = cm.differenceMinor;
      final status = !cm.hasPlan
          ? 'No plan this month yet.'
          : cm.last == null
          ? 'Planned ${currency.format(cm.plannedMinor)} this month.'
          : diff > 0
          ? '${currency.format(diff)} over the ${currency.format(cm.plannedMinor)} you planned.'
          : diff < 0
          ? '${currency.format(-diff)} under the ${currency.format(cm.plannedMinor)} you planned.'
          : 'Just as planned (${currency.format(cm.plannedMinor)}).';

      return DaysPage(
        trailing: LineButton(
          'Edit card',
          onPressed: () => unawaited(_edit(context, card)),
        ),
        bottom: [
          MainButton(
            'Add an expense',
            onPressed: () => unawaited(_addExpense(context, card)),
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
          const FieldLabel('Paid with this card'),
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
                    ? null
                    : currency.format(byId[s.id]!),
                subtitle: byId[s.id] != null
                    ? priceEvery(s, currency)
                    : switch (s.nextOpen(today)) {
                        final next? => 'Next ${shortDate(next, today)}',
                        null => priceEvery(s, currency),
                      },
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

class _ExpenseRow extends StatelessWidget {
  const _ExpenseRow({
    required this.item,
    required this.subtitle,
    this.monthAmount,
    required this.onTap,
  });

  final Subscription item;
  final String subtitle;
  final String? monthAmount;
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
                  color: monthAmount == null ? c.muted : c.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
