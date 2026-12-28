import 'dart:async';

import 'package:flutter/material.dart';

import '../core/billing.dart';
import '../core/cards.dart';
import '../core/dates.dart';
import '../core/money.dart';
import '../core/standing.dart';
import '../core/things.dart';
import '../data/store.dart';
import '../services/reminders.dart';
import 'badge.dart' show LogoTile;
import 'cards_page.dart' show openCardDialog;
import 'days/card_add_expense_page.dart';
import 'days/check_page.dart' show openCardCheck;
import 'days/month_page.dart'
    show cardStatusOf, monthHeadlineNote, sortedCardsOf;
import 'fit_width.dart';
import 'icon_art.dart';
import 'renewal_row.dart';
import 'rolling_text.dart';
import 'theme.dart';
import 'top_nav.dart';

const _navy = Color(0xFF264B82);

enum _ListFilter { all, bills, cards }

/// Wide / web overview replacing the old calendar: Warm Crisp Editorial
/// Dashboard or List view matching tickpocket.com.
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
    required this.onAddSeveral,
    this.onAddCard,
    this.onOpenCards,
  });

  final AppStore store;
  final Reminders reminders;
  final DateTime today;
  final VoidCallback onAddSeveral;
  final VoidCallback? onAddCard;
  final VoidCallback? onOpenCards;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late YearMonth _month = YearMonth.of(widget.today);
  _ListFilter _filter = _ListFilter.all;

  @override
  void didUpdateWidget(HomePage old) {
    super.didUpdateWidget(old);
    if (old.today != widget.today &&
        _month == YearMonth.of(old.today)) {
      _month = YearMonth.of(widget.today);
    }
  }

  void _edit([Subscription? s, DateTime? date]) => unawaited(
    openEditor(
      context,
      store: widget.store,
      reminders: widget.reminders,
      today: widget.today,
      existing: s,
      startDate: date,
    ),
  );

  Future<void> _addExpenseOn(PayCard card) async {
    await openCardDialog<void>(
      context,
      CardAddExpensePage(
        store: widget.store,
        reminders: widget.reminders,
        today: widget.today,
        card: card,
      ),
    );
  }

  Future<void> _answer(Standing x, Decision d) async {
    final target = x.next ?? widget.today;
    final DateTime? again = d == Decision.later
        ? widget.today.add(const Duration(days: 1))
        : null;
    await widget.store.decide(x.sub.id, d, target, again);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      final store = widget.store;
      final currency = store.currency;
      final currentMonth = YearMonth.of(widget.today);
      final isCurrentMonth = _month == currentMonth;
      final planDay = isCurrentMonth ? widget.today : _month.first;
      final plan = store.month(planDay);
      final checkPlan = store.month(widget.today);
      final toCheck = checkPlan.toCheck;
      final showStrip =
          toCheck.isNotEmpty && !store.sundayQuietOn(widget.today);
      final cards = sortedCardsOf(plan);
      final rows = renewalsIn(store.items, _month);
      final board = Board(store.items, widget.today);
      final next = _month.plus(1);
      final nextPlan = store.month(next.first);
      final roomy = isRoomy(context);
      final view = store.homeView;
      final monthTitle = '${monthName(_month.month)} ${_month.year}';

      return Scaffold(
        body: SingleChildScrollView(
          primary: false,
          padding: const EdgeInsets.fromLTRB(32, 22, 32, 40),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: pageWidth - 64),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _toolbar(
                    context,
                    monthTitle: monthTitle,
                    isCurrentMonth: isCurrentMonth,
                    view: view,
                    onPrev: () => setState(() => _month = _month.plus(-1)),
                    onToday: () => setState(() => _month = currentMonth),
                    onNext: () => setState(() => _month = next),
                    onView: (v) => unawaited(store.setHomeView(v)),
                  ),
                  if (store.syncFailed) ...[
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        icon: const Icon(Icons.cloud_off_outlined),
                        label: const Text('Not synced. Try again'),
                        onPressed: store.sync,
                      ),
                    ),
                  ],
                  if (showStrip) ...[
                    const SizedBox(height: 16),
                    _checkStrip(context, toCheck, currency),
                  ],
                  const SizedBox(height: 18),
                  if (store.items.isEmpty && store.cards.isEmpty)
                    _EmptyHero(
                      onAdd: () => _edit(),
                      onAddSeveral: widget.onAddSeveral,
                      onAddCard: widget.onAddCard,
                    )
                  else if (view == HomeView.dashboard)
                    _dashboard(
                      context,
                      roomy: roomy,
                      plan: plan,
                      cards: cards,
                      rows: rows,
                      asking: board.asking,
                      currency: currency,
                      next: next,
                      nextPlan: nextPlan,
                      isCurrentMonth: isCurrentMonth,
                    )
                  else
                    _list(
                      context,
                      plan: plan,
                      cards: cards,
                      rows: rows,
                      currency: currency,
                      next: next,
                      nextPlan: nextPlan,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _toolbar(
    BuildContext context, {
    required String monthTitle,
    required bool isCurrentMonth,
    required HomeView view,
    required VoidCallback onPrev,
    required VoidCallback onToday,
    required VoidCallback onNext,
    required ValueChanged<HomeView> onView,
  }) {
    final c = context.colors;
    Widget iconBtn(String tooltip, IconData icon, VoidCallback onPressed) =>
        Material(
          color: c.paper,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: c.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: IconButton(
            tooltip: tooltip,
            icon: Icon(icon, size: 18, color: c.ink),
            constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
            padding: EdgeInsets.zero,
            onPressed: onPressed,
          ),
        );

    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              Semantics(
                header: true,
                child: Text(
                  monthTitle,
                  style: TextStyle(
                    fontSize: 30,
                    height: 1.1,
                    letterSpacing: -1.1,
                    fontWeight: FontWeight.w600,
                    color: c.ink,
                  ),
                ),
              ),
              iconBtn('Previous month', Icons.chevron_left, onPrev),
              iconBtn('Next month', Icons.chevron_right, onNext),
              if (!isCurrentMonth)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    side: BorderSide(color: c.line),
                  ),
                  onPressed: onToday,
                  child: const Text('Today', style: TextStyle(fontSize: 13)),
                ),
            ],
          ),
          _ViewSwitch(view: view, onChanged: onView),
        ],
      ),
    );
  }

  Widget _checkStrip(
    BuildContext context,
    List<CardMonth> toCheck,
    Currency currency,
  ) {
    final c = context.colors;
    final store = widget.store;
    final n = toCheck.length;
    final title = n == 1
        ? '1 card to check this week'
        : '$n cards to check this week';
    return _EditorialCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 14,
        runSpacing: 10,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: c.red,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Every Sunday',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: c.red,
                      ),
                    ),
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: c.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                onPressed: () => unawaited(store.putOffSunday(widget.today)),
                child: const Text('Later'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                  backgroundColor: c.accent,
                  foregroundColor: c.onAccent,
                ),
                onPressed: () => unawaited(() async {
                  final res = await openCardCheck(
                    context,
                    store: store,
                    reminders: widget.reminders,
                    today: widget.today,
                    cardIds: [for (final m in toCheck) m.card.id],
                  );
                  if (res == 'see_all') widget.onOpenCards?.call();
                }()),
                child: const Text('Start'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dashboard(
    BuildContext context, {
    required bool roomy,
    required MonthPlan plan,
    required List<CardMonth> cards,
    required List<Renewal> rows,
    required List<Standing> asking,
    required Currency currency,
    required YearMonth next,
    required MonthPlan nextPlan,
    required bool isCurrentMonth,
  }) {
    final c = context.colors;
    final budgetSheet = _BudgetSheetCard(
      plan: plan,
      cards: cards,
      looseCount: plan.loose.length,
      currency: currency,
      today: widget.today,
      month: _month,
      next: next,
      nextTotal: nextPlan.dueMinor,
      onNextMonth: () => setState(() => _month = next),
      onOpenCards: widget.onOpenCards,
    );

    final actionCard = _ActionCheckInCard(
      asking: isCurrentMonth ? asking : const [],
      upcoming: rows,
      currency: currency,
      today: widget.today,
      month: _month,
      store: widget.store,
      onAnswer: _answer,
      onEdit: (s) => _edit(s),
      onAdd: () => _edit(null, _month.first),
    );

    final cardsDeck = _YourCardsSection(
      cards: cards,
      currency: currency,
      onOpenCards: widget.onOpenCards,
      onAddCard: widget.onAddCard,
      onAddExpense: _addExpenseOn,
    );

    final monthPayments = _MonthPaymentsCard(
      title: 'Due in ${monthName(_month.month)}',
      rows: rows,
      currency: currency,
      today: widget.today,
      store: widget.store,
      onEdit: (s) => _edit(s),
      onAdd: () => _edit(null, isCurrentMonth ? widget.today : _month.first),
      trailingAction: TextButton(
        onPressed: () => unawaited(widget.store.setHomeView(HomeView.list)),
        child: Text('Open list view', style: TextStyle(color: c.muted)),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (roomy)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: budgetSheet),
              const SizedBox(width: 24),
              Expanded(
                flex: 7,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    actionCard,
                    const SizedBox(height: 18),
                    cardsDeck,
                  ],
                ),
              ),
            ],
          )
        else ...[
          budgetSheet,
          const SizedBox(height: 18),
          actionCard,
          const SizedBox(height: 18),
          cardsDeck,
        ],
        const SizedBox(height: 22),
        monthPayments,
      ],
    );
  }

  Widget _list(
    BuildContext context, {
    required MonthPlan plan,
    required List<CardMonth> cards,
    required List<Renewal> rows,
    required Currency currency,
    required YearMonth next,
    required MonthPlan nextPlan,
  }) {
    final c = context.colors;
    final store = widget.store;
    final month = monthName(_month.month);
    final diff = plan.differenceMinor;
    final hasPlan = plan.cards.any((x) => x.hasPlan);
    final filteredRows = _filter == _ListFilter.cards
        ? const <Renewal>[]
        : rows;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _EditorialCard(
          padding: const EdgeInsets.all(20),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 12,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$month summary',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: c.muted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: RollingText(
                          currency.format(plan.dueMinor),
                          style: TextStyle(
                            fontSize: 36,
                            height: 1.05,
                            letterSpacing: -1.6,
                            fontWeight: FontWeight.w600,
                            color: c.ink,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      if (hasPlan)
                        _StatusBadge(
                          text: diff > 0
                              ? '+${currency.format(diff)} over plan'
                              : diff < 0
                              ? '${currency.format(-diff)} under plan'
                              : 'As planned',
                          alert: diff > 0,
                          good: diff <= 0,
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Bills & subscriptions ${currency.format(plan.looseMinor)}'
                    '${cards.isEmpty ? '' : '  ·  Cards ${currency.format(plan.cardsMinor)}'}',
                    style: TextStyle(fontSize: 14, color: c.muted),
                  ),
                ],
              ),
              if (cards.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (value, label) in const [
                      (_ListFilter.all, 'All'),
                      (_ListFilter.bills, 'Bills'),
                      (_ListFilter.cards, 'Cards'),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: _filter == value,
                        onSelected: (_) => setState(() => _filter = value),
                      ),
                  ],
                ),
            ],
          ),
        ),
        if (cards.isNotEmpty && _filter != _ListFilter.bills) ...[
          const SizedBox(height: 18),
          _EditorialCard(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Cards',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                    ),
                    Text(
                      currency.format(plan.cardsMinor),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: c.ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final cm in cards)
                  () {
                    final (status, over) = cardStatusOf(cm, currency);
                    return InkWell(
                      onTap: widget.onOpenCards,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          border: Border(top: BorderSide(color: c.line)),
                        ),
                        child: Row(
                          children: [
                            ArtIcon(
                              IconArt.card(cm.card),
                              size: 38,
                              color: over ? c.red : c.ink,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    cm.card.name,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: c.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '$status · ${cm.items.length} '
                                    '${cm.items.length == 1 ? 'expense' : 'expenses'}',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: over ? c.red : c.muted,
                                      fontWeight: over
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                minimumSize: const Size(0, 36),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                              ),
                              onPressed: () =>
                                  unawaited(_addExpenseOn(cm.card)),
                              child: const Text('+ Expense'),
                            ),
                            const SizedBox(width: 8),
                            FitWidth(
                              child: Text(
                                currency.format(cm.amountMinor),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: over ? c.red : c.ink,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }(),
              ],
            ),
          ),
        ],
        if (_filter != _ListFilter.cards) ...[
          const SizedBox(height: 18),
          _MonthPaymentsCard(
            title: 'Payments in $month',
            rows: filteredRows,
            currency: currency,
            today: widget.today,
            store: store,
            onEdit: (s) => _edit(s),
            onAdd: () =>
                _edit(null, _month == YearMonth.of(widget.today) ? widget.today : _month.first),
          ),
        ],
        if (nextPlan.dueMinor > 0) ...[
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() => _month = next),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      'Next month: ${monthName(next.month)}'
                      '${next.year == widget.today.year ? '' : ' ${next.year}'}',
                      style: TextStyle(fontSize: 14, color: c.muted),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          currency.format(nextPlan.dueMinor),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: c.ink,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(Icons.chevron_right, size: 18, color: c.muted),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _EditorialCard extends StatelessWidget {
  const _EditorialCard({
    required this.child,
    this.padding = const EdgeInsets.all(22),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: c.shadow * 0.28),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.text,
    this.alert = false,
    this.good = false,
  });

  final String text;
  final bool alert;
  final bool good;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = alert ? c.red : good ? c.paid : c.muted;
    final bg = alert
        ? c.red.withValues(alpha: 0.1)
        : good
        ? c.paid.withValues(alpha: 0.1)
        : c.chip;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

class _ViewSwitch extends StatelessWidget {
  const _ViewSwitch({required this.view, required this.onChanged});

  final HomeView view;
  final ValueChanged<HomeView> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget item(HomeView v, IconData icon, String label) {
      final on = view == v;
      return Semantics(
        button: true,
        selected: on,
        child: Material(
          color: on ? c.button : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onChanged(v),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 16,
                    color: on ? c.onButton : c.muted,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: on ? c.onButton : c.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.paper,
        border: Border.all(color: c.line),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          item(HomeView.dashboard, Icons.grid_view_rounded, 'Dashboard'),
          item(HomeView.list, Icons.format_list_bulleted, 'List'),
        ],
      ),
    );
  }
}

class _BudgetSheetCard extends StatelessWidget {
  const _BudgetSheetCard({
    required this.plan,
    required this.cards,
    required this.looseCount,
    required this.currency,
    required this.today,
    required this.month,
    required this.next,
    required this.nextTotal,
    required this.onNextMonth,
    this.onOpenCards,
  });

  final MonthPlan plan;
  final List<CardMonth> cards;
  final int looseCount;
  final Currency currency;
  final DateTime today;
  final YearMonth month;
  final YearMonth next;
  final int nextTotal;
  final VoidCallback onNextMonth;
  final VoidCallback? onOpenCards;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mName = monthName(month.month);
    final diff = plan.differenceMinor;
    final hasPlan = plan.cards.any((x) => x.hasPlan);
    final cardsOver = cards.fold(0, (s, x) => s + x.overMinor);
    final cardsBase = (plan.cardsMinor - cardsOver).clamp(0, plan.cardsMinor);
    final loose = plan.looseMinor;
    final totalSeg = loose + cardsBase + cardsOver;

    String statusLabel() {
      if (!hasPlan) {
        return cards.isEmpty
            ? '$looseCount ${looseCount == 1 ? 'bill' : 'bills'}'
            : '${cards.length} ${cards.length == 1 ? 'card' : 'cards'}';
      }
      if (diff > 0) return '+${currency.format(diff)} over plan';
      if (diff < 0) return '${currency.format(-diff)} under plan';
      return 'As planned';
    }

    return _EditorialCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                '$mName budget',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: c.muted,
                ),
              ),
              _StatusBadge(
                text: statusLabel(),
                alert: hasPlan && diff > 0,
                good: hasPlan && diff <= 0,
              ),
            ],
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: RollingText(
              currency.format(plan.dueMinor),
              style: TextStyle(
                fontSize: 42,
                height: 1.05,
                letterSpacing: -1.8,
                fontWeight: FontWeight.w600,
                color: c.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            cards.isEmpty
                ? 'Total due in $mName'
                : 'Total due across bills and ${cards.length} '
                      '${cards.length == 1 ? 'card' : 'cards'}',
            style: TextStyle(fontSize: 13.5, color: c.muted),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: SizedBox(
              height: 9,
              child: totalSeg <= 0
                  ? ColoredBox(color: c.chip)
                  : Row(
                      children: [
                        if (loose > 0)
                          Expanded(flex: loose, child: ColoredBox(color: c.ink)),
                        if (loose > 0 && (cardsBase > 0 || cardsOver > 0))
                          const SizedBox(width: 2),
                        if (cardsBase > 0)
                          Expanded(
                            flex: cardsBase,
                            child: const ColoredBox(color: _navy),
                          ),
                        if (cardsBase > 0 && cardsOver > 0)
                          const SizedBox(width: 2),
                        if (cardsOver > 0)
                          Expanded(
                            flex: cardsOver,
                            child: ColoredBox(color: c.red),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),
          _sheetRow(
            context,
            label: cards.isEmpty
                ? 'Bills & subscriptions'
                : 'Direct debits & bills',
            value: currency.format(plan.looseMinor),
          ),
          for (final cm in cards)
            _sheetRow(
              context,
              label: cm.card.name,
              value: currency.format(cm.amountMinor),
              alert: cm.hasPlan && cm.overMinor > 0,
              onTap: onOpenCards,
            ),
          if (cards.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              monthHeadlineNote(plan, currency, today),
              style: TextStyle(fontSize: 12.5, color: c.muted),
            ),
          ],
          if (nextTotal > 0) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.line)),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: onNextMonth,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${monthName(next.month)}'
                          '${next.year == today.year ? '' : ' ${next.year}'}',
                          style: TextStyle(fontSize: 13.5, color: c.muted),
                        ),
                      ),
                      FitWidth(
                        child: Text(
                          currency.format(nextTotal),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: c.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right, size: 16, color: c.muted),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sheetRow(
    BuildContext context, {
    required String label,
    required String value,
    bool alert = false,
    VoidCallback? onTap,
  }) {
    final c = context.colors;
    final row = Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.line.withValues(alpha: 0.7))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, color: c.muted),
            ),
          ),
          const SizedBox(width: 12),
          FitWidth(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: alert ? c.red : c.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
    return onTap == null ? row : InkWell(onTap: onTap, child: row);
  }
}

class _ActionCheckInCard extends StatelessWidget {
  const _ActionCheckInCard({
    required this.asking,
    required this.upcoming,
    required this.currency,
    required this.today,
    required this.month,
    required this.store,
    required this.onAnswer,
    required this.onEdit,
    required this.onAdd,
  });

  final List<Standing> asking;
  final List<Renewal> upcoming;
  final Currency currency;
  final DateTime today;
  final YearMonth month;
  final AppStore store;
  final Future<void> Function(Standing, Decision) onAnswer;
  final ValueChanged<Subscription> onEdit;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shownAsking = asking.take(2).toList();
    final preview = upcoming.take(3).toList();

    return _EditorialCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shownAsking.isNotEmpty
                          ? 'Before each bill'
                          : 'Month check-in',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: shownAsking.isNotEmpty ? c.red : c.paid,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      shownAsking.isNotEmpty
                          ? 'Keep, cancel, or pay'
                          : preview.isEmpty
                          ? 'Nothing due in ${monthName(month.month)}'
                          : 'All caught up for now',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.4,
                        color: c.ink,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: onAdd,
                child: const Text('+ Add'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (shownAsking.isNotEmpty)
            for (final (i, x) in shownAsking.indexed)
              Container(
                margin: EdgeInsets.only(top: i == 0 ? 0 : 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.line),
                ),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final info = InkWell(
                      onTap: () => onEdit(x.sub),
                      child: Row(
                        children: [
                          LogoTile.of(x.sub, size: 36),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  x.sub.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: c.ink,
                                  ),
                                ),
                                Text(
                                  [
                                    dayWord(x.next!, today),
                                    currency.priceOf(x.sub),
                                    if (store.cards.isNotEmpty)
                                      store.findCard(x.sub.cardId)?.name ??
                                          'Direct debit',
                                  ].join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: c.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                    final buttons = Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            side: BorderSide(color: c.line),
                          ),
                          onPressed: () => unawaited(
                            onAnswer(
                              x,
                              x.sub.ask == Ask.keep
                                  ? Decision.cancelled
                                  : Decision.later,
                            ),
                          ),
                          child: Text(
                            x.sub.ask == Ask.keep ? 'Cancel' : 'Later',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            backgroundColor: c.button,
                            foregroundColor: c.onButton,
                          ),
                          onPressed: () => unawaited(
                            onAnswer(
                              x,
                              x.sub.ask == Ask.keep
                                  ? Decision.keep
                                  : Decision.paid,
                            ),
                          ),
                          child: Text(
                            x.sub.ask == Ask.keep ? 'Keep' : 'Paid',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
                    );
                    if (box.maxWidth >= 420 &&
                        MediaQuery.textScalerOf(context).scale(14) <= 18) {
                      return Row(
                        children: [
                          Expanded(child: info),
                          const SizedBox(width: 12),
                          buttons,
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [info, const SizedBox(height: 10), buttons],
                    );
                  },
                ),
              )
          else if (preview.isEmpty)
            Text(
              'Add a payment to see it in your month summary.',
              style: TextStyle(fontSize: 14, color: c.muted),
            )
          else
            for (final r in preview)
              InkWell(
                onTap: () => onEdit(r.sub),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: c.line)),
                  ),
                  child: Row(
                    children: [
                      LogoTile.of(r.sub, size: 32),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          r.sub.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: c.ink,
                          ),
                        ),
                      ),
                      Text(
                        friendlyDate(r.date, today),
                        style: TextStyle(fontSize: 13, color: c.muted),
                      ),
                      const SizedBox(width: 14),
                      FitWidth(
                        child: Text(
                          currency.priceOf(r.sub),
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: c.ink,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _YourCardsSection extends StatelessWidget {
  const _YourCardsSection({
    required this.cards,
    required this.currency,
    this.onOpenCards,
    this.onAddCard,
    required this.onAddExpense,
  });

  final List<CardMonth> cards;
  final Currency currency;
  final VoidCallback? onOpenCards;
  final VoidCallback? onAddCard;
  final Future<void> Function(PayCard) onAddExpense;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return _EditorialCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Your cards',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.4,
                    color: c.ink,
                  ),
                ),
              ),
              if (cards.isNotEmpty && onOpenCards != null)
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  onPressed: onOpenCards,
                  child: const Text('See all'),
                )
              else if (onAddCard != null)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    side: BorderSide(color: c.line),
                  ),
                  onPressed: onAddCard,
                  child: const Text('Add a card', style: TextStyle(fontSize: 13)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (cards.isEmpty)
            Text(
              'Track your monthly card spend alongside your bills. TickPocket '
              'only keeps the name, look, and weekly totals you enter.',
              style: TextStyle(fontSize: 14, height: 1.45, color: c.muted),
            )
          else
            LayoutBuilder(
              builder: (context, box) {
                final cols = box.maxWidth >= 480 ? 2 : 1;
                final gap = 12.0;
                final w = (box.maxWidth - gap * (cols - 1)) / cols;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final cm in cards)
                      SizedBox(
                        width: w,
                        child: _cardTile(context, cm),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _cardTile(BuildContext context, CardMonth cm) {
    final c = context.colors;
    final (status, over) = cardStatusOf(cm, currency);
    return Material(
      color: c.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: c.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpenCards,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  ArtIcon(
                    IconArt.card(cm.card),
                    size: 40,
                    color: over ? c.red : c.ink,
                  ),
                  _StatusBadge(
                    text: status,
                    alert: over,
                    good: cm.hasPlan && !over,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                cm.card.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: c.ink,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      currency.format(cm.amountMinor),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.8,
                        color: over ? c.red : c.ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: () => unawaited(onAddExpense(cm.card)),
                    child: const Text(
                      '+ Expense',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
              Text(
                '${cm.items.length} '
                '${cm.items.length == 1 ? 'expense' : 'expenses'} tracked',
                style: TextStyle(fontSize: 12.5, color: c.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthPaymentsCard extends StatelessWidget {
  const _MonthPaymentsCard({
    required this.title,
    required this.rows,
    required this.currency,
    required this.today,
    required this.store,
    required this.onEdit,
    required this.onAdd,
    this.trailingAction,
  });

  final String title;
  final List<Renewal> rows;
  final Currency currency;
  final DateTime today;
  final AppStore store;
  final ValueChanged<Subscription> onEdit;
  final VoidCallback onAdd;
  final Widget? trailingAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return _EditorialCard(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.3,
                  color: c.ink,
                ),
              ),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  if (trailingAction != null) trailingAction!,
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    onPressed: onAdd,
                    child: const Text('+ Add payment'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12, top: 4),
              child: Text(
                'Nothing due in this month yet.',
                style: TextStyle(fontSize: 14.5, color: c.muted),
              ),
            )
          else
            for (final r in rows)
              () {
                final cardName = store.findCard(r.sub.cardId)?.name;
                final subText = [
                  friendlyDate(r.date, today),
                  r.sub.cycle.label,
                  if (store.cards.isNotEmpty) cardName ?? 'Direct debit',
                ].join(' · ');
                return RenewalRow(
                  leading: LogoTile.of(r.sub, size: 40),
                  title: r.sub.name,
                  subtitle: subText,
                  price: currency.priceOf(r.sub),
                  muted: r.sub.reminders.isEmpty,
                  onTap: () => onEdit(r.sub),
                );
              }(),
        ],
      ),
    );
  }
}

class _EmptyHero extends StatelessWidget {
  const _EmptyHero({
    required this.onAdd,
    required this.onAddSeveral,
    this.onAddCard,
  });

  final VoidCallback onAdd;
  final VoidCallback onAddSeveral;
  final VoidCallback? onAddCard;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return _EditorialCard(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Know your month before it ends.',
            style: TextStyle(
              fontSize: 28,
              height: 1.1,
              letterSpacing: -1.0,
              fontWeight: FontWeight.w600,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Add a bill, subscription, or credit card to track your monthly '
            'budget without bank logins.',
            style: TextStyle(fontSize: 15.5, height: 1.5, color: c.muted),
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 46),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  backgroundColor: c.accent,
                  foregroundColor: c.onAccent,
                ),
                onPressed: onAdd,
                child: const Text('Add a renewal'),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 46),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  side: BorderSide(color: c.line),
                ),
                onPressed: onAddSeveral,
                child: const Text('Add several at once'),
              ),
              if (onAddCard != null)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    side: BorderSide(color: c.line),
                  ),
                  onPressed: onAddCard,
                  child: const Text('Add a card'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
