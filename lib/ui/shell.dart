import 'dart:async';

import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../core/cards.dart';
import '../data/store.dart';
import '../services/reminders.dart';
import '../services/updater.dart';
import 'add_several.dart';
import 'cards_page.dart';
import 'days/card_form_page.dart';
import 'days/home.dart';
import 'home_page.dart';
import 'items_page.dart';
import 'settings_page.dart';
import 'top_nav.dart';
import 'update_sheet.dart';

enum _Tab { calendar, cards, items, settings }

/// Phones show one payment at a time. Computers and large tablets show tabs,
/// each of which keeps its place while another is showing.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.store,
    required this.session,
    required this.reminders,
    required this.today,
    this.updater,
    this.offerSeveral = false,
  });

  final AppStore store;
  final AppSession session;
  final Reminders reminders;
  final DateTime today;

  /// Null when something else, like the Play Store, handles updates.
  final Updater? updater;

  /// Whether to offer, once, to add everything someone pays for.
  final bool offerSeveral;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  _Tab _tab = _Tab.calendar;

  bool _wide = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final wide = isWide(context);
    if (wide == _wide) return;
    _wide = wide;
    widget.store.removeListener(_offer);
    // On a phone, an empty list is its own invitation.
    if (wide && widget.offerSeveral && !widget.store.offeredSeveral) {
      widget.store.addListener(_offer);
      WidgetsBinding.instance.addPostFrameCallback((_) => _offer());
    }
  }

  @override
  void dispose() {
    widget.store.removeListener(_offer);
    super.dispose();
  }

  /// Waits for the account's items, so someone who has a list isn't asked to
  /// start one.
  void _offer() {
    final store = widget.store;
    if (!mounted || !_wide || !store.complete) return;
    if (ModalRoute.of(context)?.isCurrent == false) return;
    store.removeListener(_offer);
    if (store.items.length >= 3) return;
    unawaited(store.markOfferedSeveral());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_addSeveral(offered: true));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _addSeveral({bool offered = false}) => openAddSeveral(
    context,
    offered: offered,
    store: widget.store,
    reminders: widget.reminders,
    today: widget.today,
    onAddCard: () => unawaited(_addCard()),
  );

  Future<void> _addCard() async {
    final res = await openCardDialog<Object?>(
      context,
      CardFormPage(
        store: widget.store,
        reminders: widget.reminders,
        today: widget.today,
      ),
    );
    if (res is PayCard && mounted) {
      _show(_Tab.cards);
    }
  }

  void _show(_Tab tab) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) => !_wide
      ? DaysHome(
          store: widget.store,
          session: widget.session,
          reminders: widget.reminders,
          today: widget.today,
          updater: widget.updater,
        )
      : ListenableBuilder(
          listenable: widget.store,
          builder: (context, _) {
            final hasCards = widget.store.cards.isNotEmpty;
            final current = !hasCards && _tab == _Tab.cards
                ? _Tab.calendar
                : _tab;
            return PopScope(
              // Back goes to the calendar first, then leaves the app.
              canPop: current == _Tab.calendar,
              onPopInvokedWithResult: (popped, _) {
                if (!popped) _show(_Tab.calendar);
              },
              child: _layout(context, current, hasCards),
            );
          },
        );

  final _pages = GlobalKey();

  Widget _layout(BuildContext context, _Tab current, bool hasCards) {
    final visible = [
      _Tab.calendar,
      if (hasCards) _Tab.cards,
      _Tab.items,
      _Tab.settings,
    ];
    final stackIndex = visible.indexOf(current);
    // The key keeps every page as it was when the window changes shape.
    final pages = KeyedSubtree(
      key: _pages,
      child: IndexedStack(
        index: stackIndex,
        children: [
          HomePage(
            store: widget.store,
            reminders: widget.reminders,
            today: widget.today,
            onAddSeveral: _addSeveral,
            onAddCard: () => unawaited(_addCard()),
            onOpenCards: () => _show(_Tab.cards),
          ),
          if (hasCards)
            CardsPage(
              store: widget.store,
              reminders: widget.reminders,
              today: widget.today,
              onAddCard: () => unawaited(_addCard()),
            ),
          ItemsPage(
            store: widget.store,
            reminders: widget.reminders,
            today: widget.today,
            onAddSeveral: _addSeveral,
          ),
          SettingsPage(
            store: widget.store,
            session: widget.session,
            reminders: widget.reminders,
            today: widget.today,
            updater: widget.updater,
          ),
        ],
      ),
    );
    final banner = switch (widget.updater) {
      final u? => UpdateBanner(updater: u),
      null => null,
    };
    return Scaffold(
      body: Column(
        children: [
          TopNav(
            selected: stackIndex,
            showCards: hasCards,
            onSelected: (i) => _show(visible[i]),
            onAdd: () => unawaited(_addSeveral()),
            onAddCard: () => unawaited(_addCard()),
          ),
          Expanded(child: pages),
          ?banner,
        ],
      ),
    );
  }
}
