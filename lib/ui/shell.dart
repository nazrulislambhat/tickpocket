import 'dart:async';

import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../core/cards.dart';
import '../core/config.dart';
import '../data/store.dart';
import '../services/reminders.dart';
import '../services/updater.dart';
import 'add_several.dart';
import 'blocks/panel.dart';
import 'cards_page.dart';
import 'days/all_page.dart';
import 'days/card_form_page.dart';
import 'days/home.dart';
import 'days/pick_page.dart';
import 'home_page.dart';
import 'items_page.dart';
import 'settings_page.dart';
import 'theme.dart';
import 'top_nav.dart';
import 'update_sheet.dart';

enum _Tab {
  month('Month'),
  cards('Cards'),
  items('Everything'),
  settings('Settings');

  const _Tab(this.label);
  final String label;
}

/// The Android app on a phone shows one payment at a time. Everywhere else the
/// month is made of blocks: tabs along the top of a computer, or at the bottom
/// of a phone.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.store,
    required this.session,
    required this.reminders,
    required this.today,
    this.updater,
  });

  final AppStore store;
  final AppSession session;
  final Reminders reminders;
  final DateTime today;

  /// Null when something else, like the Play Store, handles updates.
  final Updater? updater;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  _Tab _tab = _Tab.month;
  final _pages = GlobalKey();

  Future<void> _add() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    return isWide(context)
        ? openAddSeveral(
            context,
            store: widget.store,
            reminders: widget.reminders,
            today: widget.today,
            onAddCard: () => unawaited(_addCard()),
          )
        : _open(
            PickPage(
              store: widget.store,
              reminders: widget.reminders,
              today: widget.today,
            ),
          );
  }

  Future<void> _addCard() async {
    final res = await openPanel<Object?>(
      context,
      CardFormPage(
        store: widget.store,
        reminders: widget.reminders,
        today: widget.today,
      ),
    );
    if (res is PayCard && mounted) _show(_Tab.cards);
  }

  Future<void> _open(Widget page) =>
      Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));

  void _show(_Tab tab) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _tab = tab);
  }

  SettingsPage _settings() => SettingsPage(
    store: widget.store,
    session: widget.session,
    reminders: widget.reminders,
    today: widget.today,
    updater: widget.updater,
  );

  void _everything() => isWide(context)
      ? _show(_Tab.items)
      : unawaited(
          _open(
            AllPage(
              store: widget.store,
              reminders: widget.reminders,
              today: widget.today,
            ),
          ),
        );

  @override
  Widget build(BuildContext context) {
    if (!context.blocks) {
      return DaysHome(
        store: widget.store,
        session: widget.session,
        reminders: widget.reminders,
        today: widget.today,
        updater: widget.updater,
      );
    }
    final wide = isWide(context);
    // On a phone, the other two are pages of their own.
    final tabs = wide ? _Tab.values : const [_Tab.month, _Tab.cards];
    final current = tabs.contains(_tab) ? _tab : _Tab.month;
    return PopScope(
      // Back goes to the month first, then leaves the app.
      canPop: current == _Tab.month,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _show(_Tab.month);
      },
      child: _layout(context, wide, tabs, current),
    );
  }

  Widget _layout(
    BuildContext context,
    bool wide,
    List<_Tab> tabs,
    _Tab current,
  ) {
    final onSettings = wide ? null : () => unawaited(_open(_settings()));
    // The key keeps every page as it was when the window changes shape.
    final pages = KeyedSubtree(
      key: _pages,
      child: IndexedStack(
        index: tabs.indexOf(current),
        children: [
          HomePage(
            store: widget.store,
            reminders: widget.reminders,
            today: widget.today,
            onAdd: () => unawaited(_add()),
            onAddCard: () => unawaited(_addCard()),
            onOpenCards: () => _show(_Tab.cards),
            onEverything: _everything,
            onSettings: onSettings,
            onSignIn: Config.hasBackend && widget.session.isGuest
                ? () => unawaited(widget.session.goToSignIn())
                : null,
          ),
          CardsPage(
            store: widget.store,
            reminders: widget.reminders,
            today: widget.today,
            onAddCard: () => unawaited(_addCard()),
            onSettings: onSettings,
          ),
          if (wide) ...[
            ItemsPage(
              store: widget.store,
              reminders: widget.reminders,
              today: widget.today,
              onAddSeveral: () => unawaited(_add()),
            ),
            _settings(),
          ],
        ],
      ),
    );
    final banner = switch (widget.updater) {
      final u? => UpdateBanner(updater: u),
      null => null,
    };
    final names = [for (final t in tabs) t.label];
    final onCards = current == _Tab.cards;
    final add = onCards ? 'Add a card' : 'Add a payment';
    void onAdd() => unawaited(onCards ? _addCard() : _add());
    void onSelected(int i) => _show(tabs[i]);
    return Scaffold(
      bottomNavigationBar: wide
          ? null
          : BottomNav(
              tabs: names,
              selected: tabs.indexOf(current),
              onSelected: onSelected,
              add: add,
              onAdd: onAdd,
            ),
      body: Column(
        children: [
          if (wide)
            TopNav(
              tabs: names,
              selected: tabs.indexOf(current),
              onSelected: onSelected,
              add: add,
              onAdd: onAdd,
            ),
          Expanded(key: const ValueKey('pages'), child: pages),
          ?banner,
        ],
      ),
    );
  }
}
