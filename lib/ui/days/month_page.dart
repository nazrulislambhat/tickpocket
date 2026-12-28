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
import 'card_page.dart';
import 'one_page.dart';
import 'parts.dart';
import 'pick_page.dart';
import 'words.dart';

String monthHeadlineNote(MonthPlan plan, Currency currency, DateTime today) {
  final parts = <String>[];
  if (plan.cards.any((c) => c.hasPlan)) {
    final diff = plan.differenceMinor;
    if (diff > 0) {
      parts.add('${currency.format(diff)} more than planned.');
    } else if (diff < 0) {
      parts.add('${currency.format(-diff)} less than planned.');
    } else {
      parts.add('Just as planned.');
    }
  }
  if (plan.cards.isNotEmpty) {
    DateTime? latest;
    for (final c in plan.cards) {
      final d = c.last?.day;
      if (d != null && (latest == null || d.isAfter(latest))) latest = d;
    }
    if (latest == null) {
      parts.add('Cards not checked yet.');
    } else if (latest == today) {
      parts.add('Cards checked today.');
    } else {
      parts.add('Cards checked ${dayPhrase(latest, today)}.');
    }
  }
  return parts.join(' ');
}

(String, bool) cardStatusOf(CardMonth cm, Currency currency) {
  if (cm.hasPlan) {
    if (cm.overMinor > 0) {
      return ('${currency.format(cm.overMinor)} over plan', true);
    }
    if (cm.differenceMinor < 0) {
      return ('${currency.format(-cm.differenceMinor)} under plan', false);
    }
    return ('As planned', false);
  }
  if (cm.last != null && cm.amountMinor == 0) {
    return ('Nothing on it', false);
  }
  return ('No plan', false);
}

List<CardMonth> sortedCardsOf(MonthPlan plan) => [...plan.cards]
  ..sort((a, b) {
    final byAmount = b.amountMinor.compareTo(a.amountMinor);
    return byAmount != 0
        ? byAmount
        : a.card.name.toLowerCase().compareTo(b.card.name.toLowerCase());
  });

List<({Subscription sub, int count, int total})> groupedLooseOf(
  MonthPlan plan,
) {
  final grouped = <String, ({Subscription sub, int count, int total})>{};
  for (final r in plan.loose) {
    final prev = grouped[r.sub.id];
    grouped[r.sub.id] = (
      sub: r.sub,
      count: (prev?.count ?? 0) + 1,
      total: (prev?.total ?? 0) + r.sub.amountMinor,
    );
  }
  return grouped.values.toList()
    ..sort((a, b) {
      final byAmount = b.total.compareTo(a.total);
      return byAmount != 0
          ? byAmount
          : a.sub.name.toLowerCase().compareTo(b.sub.name.toLowerCase());
    });
}

/// Everything due this month: all cards (from totals + remaining plan) and all
/// loose items.
class MonthPage extends StatelessWidget {
  const MonthPage({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
  });

  final AppStore store;
  final Reminders reminders;
  final DateTime today;

  void _open(BuildContext context, Widget page) => unawaited(
    Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page)),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final c = context.colors;
      final currency = store.currency;
      final plan = store.month(today);
      final month = monthName(today.month);
      final cards = sortedCardsOf(plan);
      final loose = groupedLooseOf(plan);
      final note = monthHeadlineNote(plan, currency, today);

      return DaysPage(
        trailing: PlusButton(
          onPressed: () => _open(
            context,
            PickPage(store: store, reminders: reminders, today: today),
          ),
        ),
        children: [
          Semantics(
            label: '${currency.format(plan.dueMinor)} due in $month',
            header: true,
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    currency.format(plan.dueMinor),
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      fontSize: 64,
                      height: 1,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -3.6,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                BigTitle('due in $month', size: 32),
              ],
            ),
          ),
          if (cards.isNotEmpty && loose.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Bills ${currency.format(plan.looseMinor)} (${plan.loose.length}) · '
              'Cards ${currency.format(plan.cardsMinor)} (${cards.length})',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: c.ink,
              ),
            ),
          ],
          if (note.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              note,
              style: TextStyle(fontSize: 17, height: 1.4, color: c.muted),
            ),
          ],
          if (cards.isNotEmpty) ...[
            _SectionHead(
              title: 'Cards',
              total: currency.format(plan.cardsMinor),
            ),
            for (final cm in cards)
              () {
                final (status, over) = cardStatusOf(cm, currency);
                return _MonthRow(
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
                  onTap: () => _open(
                    context,
                    CardPage(
                      store: store,
                      reminders: reminders,
                      today: today,
                      id: cm.card.id,
                    ),
                  ),
                );
              }(),
          ],
          if (loose.isNotEmpty) ...[
            _SectionHead(
              title: 'Everything else',
              total: currency.format(plan.looseMinor),
            ),
            for (final entry in loose)
              _MonthRow(
                icon: ArtIcon(IconArt.item(entry.sub), size: 36, color: c.ink),
                title: entry.sub.name,
                subtitle: entry.count > 1
                    ? '${entry.count} payments'
                    : priceEvery(entry.sub, currency),
                subtitleColor: c.muted,
                amount: currency.format(entry.total),
                onTap: () => _open(
                  context,
                  OnePage(
                    store: store,
                    reminders: reminders,
                    today: today,
                    id: entry.sub.id,
                  ),
                ),
              ),
          ],
        ],
      );
    },
  );
}

class _SectionHead extends StatelessWidget {
  const _SectionHead({required this.title, required this.total});

  final String title;
  final String total;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 10),
    child: Semantics(
      header: true,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
          ),
          Text(
            total,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    ),
  );
}

class _MonthRow extends StatelessWidget {
  const _MonthRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.subtitleColor,
    this.boldSubtitle = false,
    required this.amount,
    required this.onTap,
  });

  final Widget icon;
  final String title;
  final String subtitle;
  final Color subtitleColor;
  final bool boldSubtitle;
  final String amount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: c.line, width: 1.5)),
          ),
          child: Row(
            children: [
              icon,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 15,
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
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: max(80.0, MediaQuery.sizeOf(context).width * 0.28),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    amount,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
