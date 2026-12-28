import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/billing.dart';
import '../core/cards.dart';
import '../core/money.dart';
import '../services/answers.dart';
import 'remote.dart';

enum HomeView { dashboard, list }

/// Offline-first store. Every change is saved on the phone first, then sent to
/// the account. Changes made offline wait in [_dirty] / [_deleted].
class AppStore extends ChangeNotifier {
  AppStore(this._prefs, {this.onChanged, this.answers})
    : currency = Currency.parse(_prefs.getString('currency')),
      appearance = ValueNotifier(
        ThemeMode.values.asNameMap()[_prefs.getString('appearance')] ??
            ThemeMode.system,
      );

  final SharedPreferences _prefs;

  /// Called after the list changes, to reschedule reminders.
  final void Function(List<Subscription> items)? onChanged;

  /// Where answers given on notifications wait.
  final Future<(List<Answer>, Future<void> Function())> Function()? answers;

  Currency currency;

  /// Light, dark or whatever the phone uses.
  final ValueNotifier<ThemeMode> appearance;
  bool syncFailed = false;
  bool syncing = false;

  String? _userId;
  Remote? _remote;
  List<Subscription> _items = [];
  Set<String> _dirty = {};
  Set<String> _deleted = {};

  List<PayCard> _cards = [];
  List<CardCheck> _checks = [];
  Set<String> _dirtyCards = {};
  Set<String> _deletedCards = {};

  /// Keys of totals, see [CardCheck.key].
  Set<String> _dirtyChecks = {};

  /// The currency was changed here and the account doesn't know yet.
  bool _currencyDirty = false;
  Timer? _retry;
  var _failures = 0;

  /// Items, cards and totals the database turned down. Kept on the phone and skipped until they
  /// are edited, so they can't hold up everything else.
  final Set<String> _refused = {};

  /// The list is complete: there is no account, or its items have arrived.
  bool get complete => _ready && (_remote == null || _pulled);
  bool _ready = false;
  bool _pulled = false;

  /// Whether this phone or browser has offered to add several things at once.
  bool get offeredSeveral => _prefs.getBool('offered_several') ?? false;
  Future<void> markOfferedSeveral() => _prefs.setBool('offered_several', true);

  HomeView get homeView =>
      HomeView.values.asNameMap()[_prefs.getString('home_view')] ??
      HomeView.dashboard;

  Future<void> setHomeView(HomeView view) async {
    await _prefs.setString('home_view', view.name);
    notifyListeners();
  }

  /// How many saved items couldn't be read, until the person has been told.
  int unreadable = 0;
  Future<void> _queue = Future.value();

  List<Subscription> get items => List.unmodifiable(_items);
  bool get hasUnsynced =>
      _dirty.isNotEmpty ||
      _deleted.isNotEmpty ||
      _dirtyCards.isNotEmpty ||
      _deletedCards.isNotEmpty ||
      _dirtyChecks.isNotEmpty ||
      _currencyDirty;

  /// In order of name.
  List<PayCard> get cards => List.unmodifiable(_cards);
  List<CardCheck> get checks => List.unmodifiable(_checks);

  MonthPlan month(DateTime today) =>
      MonthPlan(items: _items, cards: _cards, checks: _checks, today: today);

  /// The day on or after which the Sunday card check may appear again, or null.
  DateTime? get sundayAskOn {
    final raw = _prefs.getString('sunday_ask_$_scope');
    final parsed = raw == null ? null : DateTime.tryParse(raw);
    return parsed == null ? null : dateOnly(parsed);
  }

  /// Whether the Sunday check was put off for [today] ("Later").
  bool sundayQuietOn(DateTime today) => switch (sundayAskOn) {
    final d? => today.isBefore(d),
    null => false,
  };

  /// Puts the Sunday card check off until tomorrow.
  Future<void> putOffSunday(DateTime today) async {
    await _prefs.setString(
      'sunday_ask_$_scope',
      isoDate(today.add(const Duration(days: 1))),
    );
    _changed();
  }

  List<Subscription> get refused => [
    for (final s in _items)
      if (_refused.contains(s.id)) s,
  ];

  static const _guest = 'guest';
  String get _scope => _userId ?? _guest;

  /// Switches to an account, or to on-device storage when [userId] is null.
  /// Anything added before signing in moves into the account.
  Future<void> open(String? userId, Remote? remote) async {
    _retry?.cancel();
    _failures = 0;
    _ready = _pulled = false;
    _userId = userId;
    _remote = remote;
    final damaged = _read(_scope);
    if (damaged.isNotEmpty) {
      await _setAside(damaged);
      await _write();
    }
    if (userId != null) {
      final (guest, bad) = _decode(
        _prefs.getString('items_$_guest'),
        Subscription.fromJson,
      );
      final wallet = _Wallet.read(_prefs.getString('cards_$_guest'));
      final lost = [...bad, ...wallet.damaged];
      if (lost.isNotEmpty) await _setAside(lost);
      if (guest.isNotEmpty || !wallet.isEmpty || lost.isNotEmpty) {
        // Fresh ids: the same phone may sign in to a second account later.
        final ids = {for (final c in wallet.cards) c.id: newId()};
        final cards = [for (final c in wallet.cards) c.withId(ids[c.id]!)];
        final checks = [
          for (final c in wallet.checks)
            if (ids[c.cardId] case final id?) c.onCard(id),
        ];
        final moved = [
          for (final s in guest)
            (s.cardId == null ? s : s.onCard(ids[s.cardId])).withId(newId()),
        ];
        _items = [..._items, ...moved];
        _setCards([..._cards, ...cards]);
        _checks = [..._checks, ...checks];
        _dirty.addAll(moved.map((s) => s.id));
        _dirtyCards.addAll(cards.map((c) => c.id));
        _dirtyChecks.addAll(checks.map((c) => c.key));
        await _write();
        await _prefs.remove('items_$_guest');
        await _prefs.remove('cards_$_guest');
      }
    }
    _ready = true;
    await _takeAnswers();
    _changed();
    // Saved items show at once; the network catches up behind them.
    unawaited(sync());
  }

  /// Brings in what was answered on notifications while the app was closed.
  Future<void> catchUp() async {
    if (_ready && await _takeAnswers()) _changed();
  }

  Future<bool> _takeAnswers() async {
    try {
      final waiting = await answers?.call();
      if (waiting == null || waiting.$1.isEmpty) return false;
      for (final a in waiting.$1) {
        final s = _find(a.sub);
        if (s == null || s.cancelled) continue;
        final next = s
            .decided(a.decision, a.on, a.again)
            .editedOn(_editTime(s.id));
        _items = [
          for (final x in _items)
            if (x.id == a.sub) next else x,
        ];
        if (_userId != null) _dirty.add(a.sub);
      }
      await _write();
      await waiting.$2();
      return true;
    } catch (e) {
      debugPrint('Could not bring in answers: $e');
      return false;
    }
  }

  /// Records an answer about the payment on [on], to ask [again] another day.
  Future<void> decide(
    String id,
    Decision d, [
    DateTime? on,
    DateTime? again,
  ]) async {
    final s = _find(id);
    if (s != null) await save(s.decided(d, on, again));
  }

  Subscription? find(String id) => _find(id);

  /// Whether this is the first look at the app on [day].
  bool firstLook(DateTime day) {
    if (_prefs.getString('last_look') == isoDate(day)) return false;
    unawaited(_prefs.setString('last_look', isoDate(day)));
    return true;
  }

  Future<void> save(Subscription s) => _save(s.editedOn(_editTime(s.id)));

  /// Now, but always later than the last edit, even if this phone's clock is
  /// slow. Otherwise the change would look old and be ignored.
  DateTime _editTime(String id) => _after(_find(id)?.editedAt);

  static DateTime _after(DateTime? last) {
    final now = DateTime.now().toUtc();
    return last == null || now.isAfter(last)
        ? now
        : last.add(const Duration(milliseconds: 1));
  }

  Future<void> _save(Subscription s) async {
    _items = [
      for (final x in _items)
        if (x.id != s.id) x,
      s,
    ];
    if (_userId != null) _dirty.add(s.id);
    _deleted.remove(s.id); // It was put back.
    _refused.remove(s.id);
    await _write();
    _changed();
    unawaited(sync());
  }

  /// Adds new items together, so they are written and sent once.
  Future<void> saveAll(List<Subscription> added) async {
    final now = DateTime.now().toUtc();
    _items = [..._items, for (final s in added) s.editedOn(now)];
    if (_userId != null) _dirty.addAll(added.map((s) => s.id));
    await _write();
    _changed();
    unawaited(sync());
  }

  /// Fills in a logo found in the background, unless one was chosen meanwhile.
  Future<void> fillLogo(String id, String logo) async {
    final s = _find(id);
    // Not an edit by the person, so it keeps its time and can't beat one.
    if (s != null && s.logo.isEmpty) await _save(s.withLogo(logo));
  }

  Future<void> delete(String id) async {
    _items = [
      for (final x in _items)
        if (x.id != id) x,
    ];
    _dirty.remove(id);
    _refused.remove(id);
    if (_userId != null) _deleted.add(id);
    await _write();
    _changed();
    unawaited(sync());
  }

  PayCard? findCard(String? id) {
    for (final c in _cards) {
      if (c.id == id) return c;
    }
    return null;
  }

  void _setCards(List<PayCard> cards) => _cards = cards
    ..sort((a, b) {
      final name = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      return name != 0 ? name : a.id.compareTo(b.id);
    });

  Future<void> _saved() async {
    await _write();
    _changed();
    unawaited(sync());
  }

  /// Saves a card. With [items], exactly those are paid with it afterwards.
  Future<void> saveCard(PayCard card, {Set<String>? items}) async {
    final c = card.editedOn(_after(findCard(card.id)?.editedAt));
    _setCards([
      for (final x in _cards)
        if (x.id != c.id) x,
      c,
    ]);
    if (_userId != null) _dirtyCards.add(c.id);
    _deletedCards.remove(c.id);
    _refused.remove(c.id);
    if (items != null) {
      _move((s) => items.contains(s.id) && s.cardId != c.id, c.id);
      _move((s) => !items.contains(s.id) && s.cardId == c.id, null);
    }
    await _saved();
  }

  /// Puts an item on a card, or takes it off with null.
  Future<void> putOnCard(String itemId, String? cardId) async {
    _move((s) => s.id == itemId, cardId);
    await _saved();
  }

  void _move(bool Function(Subscription) which, String? cardId) {
    _items = [
      for (final s in _items)
        if (which(s)) _moved(s, cardId) else s,
    ];
  }

  Subscription _moved(Subscription s, String? cardId) {
    if (_userId != null) _dirty.add(s.id);
    _refused.remove(s.id);
    return s.onCard(cardId).editedOn(_after(s.editedAt));
  }

  /// Saves the card's full total on [day]. It replaces one from the same day.
  Future<void> check(String cardId, DateTime day, int amountMinor) async {
    if (findCard(cardId) == null) return;
    final c = CardCheck(
      cardId: cardId,
      day: dateOnly(day),
      amountMinor: amountMinor,
    );
    final old = _checks.where((x) => x.key == c.key).firstOrNull;
    _checks = [
      for (final x in _checks)
        if (x.key != c.key) x,
      c.editedOn(_after(old?.editedAt)),
    ];
    if (_userId != null) _dirtyChecks.add(c.key);
    _refused.remove(c.key);
    await _saved();
  }

  /// Deletes a card and its totals. Its items stay without a card, unless
  /// [withItems]. Returns what [putBack] needs to undo it.
  Future<DeletedCard?> deleteCard(String id, {bool withItems = false}) async {
    final card = findCard(id);
    if (card == null) return null;
    final gone = DeletedCard._(
      card,
      [
        for (final c in _checks)
          if (c.cardId == id) c,
      ],
      [
        for (final s in _items)
          if (s.cardId == id) s,
      ],
      withItems,
    );
    _cards = [
      for (final c in _cards)
        if (c.id != id) c,
    ];
    _checks = [
      for (final c in _checks)
        if (c.cardId != id) c,
    ];
    _dirtyCards.remove(id);
    _dirtyChecks.removeAll(gone._checks.map((c) => c.key));
    _refused.removeAll([id, ...gone._checks.map((c) => c.key)]);
    if (_userId != null) _deletedCards.add(id);
    final ids = {for (final s in gone._items) s.id};
    if (withItems) {
      _items = [
        for (final s in _items)
          if (!ids.contains(s.id)) s,
      ];
      _dirty.removeAll(ids);
      _refused.removeAll(ids);
      if (_userId != null) _deleted.addAll(ids);
    } else {
      _move((s) => ids.contains(s.id), null);
    }
    await _saved();
    return gone;
  }

  /// Undoes [deleteCard]: the card, its totals and what was on it.
  Future<void> putBack(DeletedCard gone) async {
    final id = gone._card.id;
    _setCards([
      for (final c in _cards)
        if (c.id != id) c,
      gone._card.editedOn(_after(gone._card.editedAt)),
    ]);
    final keys = {for (final c in gone._checks) c.key};
    _checks = [
      for (final c in _checks)
        if (!keys.contains(c.key)) c,
      ...gone._checks,
    ];
    final ids = {for (final s in gone._items) s.id};
    if (gone._withItems) {
      _items = [
        for (final s in _items)
          if (!ids.contains(s.id)) s,
        for (final s in gone._items) _moved(s, id),
      ];
    } else {
      // Kept items may have been edited since, so only the card goes back.
      _move((s) => ids.contains(s.id) && s.cardId == null, id);
    }
    _deletedCards.remove(id);
    _deleted.removeAll(ids);
    if (_userId != null) {
      _dirtyCards.add(id);
      _dirtyChecks.addAll(keys);
    }
    await _saved();
  }

  Future<void> setCurrency(Currency c) async {
    currency = c;
    if (_userId != null) _currencyDirty = true;
    _changed(); // Reminder texts include the price.
    await _prefs.setString('currency', c.name);
    await _write();
    unawaited(sync());
  }

  Future<void> setAppearance(ThemeMode mode) async {
    appearance.value = mode;
    await _prefs.setString('appearance', mode.name);
  }

  /// Removes this account's copy from the phone (sign out, account deletion).
  Future<void> forget(String userId) async {
    for (final k in [
      'items_',
      'cards_',
      'dirty_',
      'deleted_',
      'currency_dirty_',
      'damaged_',
      'unread_',
      'sunday_ask_',
    ]) {
      await _prefs.remove('$k$userId');
    }
  }

  /// The person has seen the notice about unreadable items.
  Future<void> dismissUnreadable() async {
    unreadable = 0;
    notifyListeners();
    await _prefs.remove('unread_$_scope');
  }

  /// Runs one at a time, so an older pull can't overwrite a newer push.
  Future<void> sync() => _queue = _queue.then((_) => _syncOnce());

  Future<void> _syncOnce() async {
    final remote = _remote;
    final user = _userId;
    if (remote == null || user == null) return;
    bool switched() => _userId != user;

    syncing = true;
    notifyListeners();
    try {
      for (final id in _deleted.toList()) {
        await remote.delete(id);
        if (switched()) return;
        _deleted.remove(id);
      }
      for (final id in _deletedCards.toList()) {
        await remote.deleteCard(id);
        if (switched()) return;
        _deletedCards.remove(id);
      }
      // Cards first: items and totals point to them.
      for (final id in _dirtyCards.toList()) {
        if (_refused.contains(id)) continue;
        final sent = findCard(id);
        final ok =
            sent == null || await _send(id, () => remote.upsertCard(sent));
        if (switched()) return;
        if (!identical(findCard(id), sent)) continue;
        ok ? _dirtyCards.remove(id) : _refused.add(id);
      }
      for (final id in _dirty.toList()) {
        if (_refused.contains(id)) continue;
        final sent = _find(id);
        if (sent == null) {
          _dirty.remove(id);
          continue;
        }
        try {
          await remote.upsert(sent);
        } on CardMissing {
          // Looked at again below, once the account's cards have arrived.
          if (switched()) return;
          continue;
        } on ItemRefused catch (e) {
          if (switched()) return;
          debugPrint('The database refused an item: $e');
          if (identical(_find(id), sent)) _refused.add(id);
          continue;
        }
        if (switched()) return;
        // Edited again while sending: keep it queued.
        if (identical(_find(id), sent)) _dirty.remove(id);
      }
      for (final key in _dirtyChecks.toList()) {
        if (_refused.contains(key)) continue;
        final sent = _findCheck(key);
        bool ok;
        try {
          ok = sent == null || await _send(key, () => remote.upsertCheck(sent));
        } on CardMissing {
          if (switched()) return;
          continue;
        }
        if (switched()) return;
        if (!identical(_findCheck(key), sent)) continue;
        ok ? _dirtyChecks.remove(key) : _refused.add(key);
      }
      final newCurrency = await _syncCurrency(remote, switched);
      if (switched()) return;
      // Items before cards, so a card can't be newer than what points to it.
      final pulled = await remote.fetch();
      if (switched()) return;
      final checks = await remote.fetchChecks();
      if (switched()) return;
      final cards = await remote.fetchCards();
      if (switched()) return;
      if (newCurrency != null && !_currencyDirty) {
        currency = newCurrency;
        await _prefs.setString('currency', newCurrency.name);
        if (switched()) return;
      }
      _items = [
        for (final s in pulled)
          if (!_dirty.contains(s.id) && !_deleted.contains(s.id)) s,
        for (final s in _items)
          if (_dirty.contains(s.id)) s,
      ];
      final loosened = _takeCards(cards, checks);
      _pulled = true;
      syncFailed = false;
      _failures = 0;
      await _write();
      _changed();
      if (loosened) unawaited(sync());
    } catch (e) {
      if (switched()) return;
      debugPrint('Sync failed: $e');
      syncFailed = true;
      _tryLater();
      await _write();
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  /// Whether the database took it. False means it never will as it is.
  Future<bool> _send(String id, Future<void> Function() send) async {
    try {
      await send();
      return true;
    } on ItemRefused catch (e) {
      debugPrint('The database refused $id: $e');
      return false;
    }
  }

  /// Takes in the account's cards and totals, keeping what is still waiting
  /// here. Returns whether an item had to leave a card deleted elsewhere.
  bool _takeCards(List<PayCard> cards, List<CardCheck> checks) {
    _setCards([
      for (final c in cards)
        if (!_dirtyCards.contains(c.id) && !_deletedCards.contains(c.id)) c,
      for (final c in _cards)
        if (_dirtyCards.contains(c.id)) c,
    ]);
    final known = {for (final c in _cards) c.id};
    _checks = [
      for (final c in checks)
        if (known.contains(c.cardId) && !_dirtyChecks.contains(c.key)) c,
      for (final c in _checks)
        if (known.contains(c.cardId) && _dirtyChecks.contains(c.key)) c,
    ];
    _dirtyChecks.retainAll({for (final c in _checks) c.key});
    var loosened = false;
    _items = [
      for (final s in _items)
        if (_dirty.contains(s.id) &&
            s.cardId != null &&
            !known.contains(s.cardId))
          () {
            loosened = true;
            return s.onCard(null);
          }()
        else
          s,
    ];
    return loosened;
  }

  /// Sends a change made here, or returns the account's currency if it differs.
  /// A new account takes the one already in use on this phone.
  Future<Currency?> _syncCurrency(
    Remote remote,
    bool Function() switched,
  ) async {
    final saved = _currencyDirty ? null : await remote.fetchCurrency();
    if (switched()) return null;
    if (saved == null) {
      final sent = currency;
      await remote.saveCurrency(sent.name);
      if (!switched() && currency == sent) _currencyDirty = false;
      return null;
    }
    final theirs = Currency.parse(saved);
    return theirs == currency ? null : theirs;
  }

  /// Tries again by itself: after 15 seconds, then less and less often.
  void _tryLater() {
    _retry?.cancel();
    final wait = Duration(seconds: 15 << min(_failures++, 5));
    _retry = Timer(wait, () => unawaited(sync()));
  }

  @override
  void dispose() {
    _retry?.cancel();
    super.dispose();
  }

  Subscription? _find(String id) {
    for (final s in _items) {
      if (s.id == id) return s;
    }
    return null;
  }

  CardCheck? _findCheck(String key) {
    for (final c in _checks) {
      if (c.key == key) return c;
    }
    return null;
  }

  void _changed() {
    notifyListeners();
    onChanged?.call(items);
  }

  /// Loads a scope and returns the text of any item that couldn't be read.
  List<String> _read(String scope) {
    final (items, damaged) = _decode(
      _prefs.getString('items_$scope'),
      Subscription.fromJson,
    );
    final wallet = _Wallet.read(_prefs.getString('cards_$scope'));
    _items = items;
    _setCards(wallet.cards);
    _checks = wallet.checks;
    _dirtyCards = wallet.dirtyCards;
    _deletedCards = wallet.deletedCards;
    _dirtyChecks = wallet.dirtyChecks;
    _refused.clear();
    unreadable = _prefs.getInt('unread_$scope') ?? 0;
    _dirty = {...?_prefs.getStringList('dirty_$scope')};
    _deleted = {...?_prefs.getStringList('deleted_$scope')};
    _currencyDirty = _prefs.getBool('currency_dirty_$scope') ?? false;
    syncFailed = false;
    return [...damaged, ...wallet.damaged];
  }

  /// Keeps the original text of damaged items before anything is saved over
  /// it, so they can still be recovered.
  Future<void> _setAside(List<String> damaged) async {
    final scope = _scope;
    unreadable += damaged.length;
    await _prefs.setStringList('damaged_$scope', [
      ...?_prefs.getStringList('damaged_$scope'),
      ...damaged,
    ]);
    await _prefs.setInt('unread_$scope', unreadable);
  }

  Future<void> _write() async {
    try {
      await _writeAll();
    } catch (e) {
      // Browsers give a website little room. The account still gets the change.
      if (!kIsWeb || _userId == null) rethrow;
      debugPrint('Could not keep a copy in this browser: $e');
    }
  }

  Future<void> _writeAll() async {
    final scope = _scope;
    final data = jsonEncode([for (final s in _items) s.toJson()]);
    final dirty = _dirty.toList();
    final deleted = _deleted.toList();
    final currencyDirty = _currencyDirty;
    final wallet = _Wallet(
      cards: _cards,
      checks: _checks,
      dirtyCards: _dirtyCards,
      deletedCards: _deletedCards,
      dirtyChecks: _dirtyChecks,
    ).toText();
    // Nothing is written for someone who has never had a card.
    if (wallet != null || _prefs.containsKey('cards_$scope')) {
      await (wallet == null
          ? _prefs.remove('cards_$scope')
          : _prefs.setString('cards_$scope', wallet));
    }
    await _prefs.setString('items_$scope', data);
    await _prefs.setStringList('dirty_$scope', dirty);
    await _prefs.setStringList('deleted_$scope', deleted);
    await _prefs.setBool('currency_dirty_$scope', currencyDirty);
  }

  static final _random = Random.secure();

  /// Random UUID v4.
  static String newId() {
    final b = List.generate(16, (_) => _random.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-${h.substring(20)}';
  }
}

/// Reads a list one at a time, so a damaged one can't take the rest with it.
/// Also returns the text of any that couldn't be read.
(List<T>, List<String>) _decode<T>(
  String? raw,
  T Function(Map<String, dynamic>) read,
) {
  if (raw == null) return ([], []);
  final Object? all;
  try {
    all = jsonDecode(raw);
  } on FormatException {
    return ([], [raw]);
  }
  return all is List ? _readAll(all, read) : ([], [raw]);
}

(List<T>, List<String>) _readAll<T>(
  List<Object?> all,
  T Function(Map<String, dynamic>) read,
) {
  final out = <T>[];
  final damaged = <String>[];
  for (final j in all) {
    try {
      out.add(read(j as Map<String, dynamic>));
    } catch (e) {
      debugPrint('Setting aside something unreadable: $e');
      damaged.add(jsonEncode(j));
    }
  }
  return (out, damaged);
}

/// A card that was just deleted, with everything needed to put it back.
class DeletedCard {
  const DeletedCard._(this._card, this._checks, this._items, this._withItems);
  final PayCard _card;
  final List<CardCheck> _checks;
  final List<Subscription> _items;
  final bool _withItems;

  String get name => _card.name;
}

/// Cards and totals as they are kept on the phone, under one key, so they can't
/// be saved halfway.
class _Wallet {
  _Wallet({
    required this.cards,
    required this.checks,
    required this.dirtyCards,
    required this.deletedCards,
    required this.dirtyChecks,
    this.damaged = const [],
  });

  _Wallet.empty([List<String> damaged = const []])
    : this(
        cards: [],
        checks: [],
        dirtyCards: {},
        deletedCards: {},
        dirtyChecks: {},
        damaged: damaged,
      );

  factory _Wallet.read(String? raw) {
    if (raw == null) return _Wallet.empty();
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final (cards, a) = _readAll(j['cards'] as List, PayCard.fromJson);
      final (checks, b) = _readAll(j['checks'] as List, CardCheck.fromJson);
      Set<String> ids(String k) => {...(j[k] as List).cast<String>()};
      return _Wallet(
        cards: cards,
        checks: checks,
        dirtyCards: ids('dirty_cards'),
        deletedCards: ids('deleted_cards'),
        dirtyChecks: ids('dirty_checks'),
        damaged: [...a, ...b],
      );
    } catch (e) {
      debugPrint('Could not read the cards: $e');
      return _Wallet.empty([raw]);
    }
  }

  final List<PayCard> cards;
  final List<CardCheck> checks;
  final Set<String> dirtyCards, deletedCards, dirtyChecks;
  final List<String> damaged;

  bool get isEmpty => cards.isEmpty && checks.isEmpty;

  /// Null when there is nothing to keep.
  String? toText() => isEmpty && deletedCards.isEmpty
      ? null
      : jsonEncode({
          'cards': [for (final c in cards) c.toJson()],
          'checks': [for (final c in checks) c.toJson()],
          'dirty_cards': [...dirtyCards],
          'deleted_cards': [...deletedCards],
          'dirty_checks': [...dirtyChecks],
        });
}
