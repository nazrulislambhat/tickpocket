import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:tickpocket/core/billing.dart';
import 'package:tickpocket/core/cards.dart';
import 'package:tickpocket/core/money.dart';
import 'package:tickpocket/data/remote.dart';
import 'package:tickpocket/data/store.dart';

Subscription _item(String name) => Subscription(
  id: AppStore.newId(),
  name: name,
  amountMinor: 100,
  cycle: BillingCycle.monthly,
  anchor: DateTime.utc(2026, 12, 21),
  color: 0xFF111113,
);

class _FakeRemote implements Remote {
  _FakeRemote({this.refuses = const {}, this.offline = false});
  final Set<String> refuses;
  bool offline;
  final rows = <String, Subscription>{};
  String? currency;
  var tries = 0;
  final cards = <String, PayCard>{};
  final checks = <String, CardCheck>{};

  @override
  Future<List<PayCard>> fetchCards() async => cards.values.toList();

  @override
  Future<void> upsertCard(PayCard c) async {
    if (offline) throw Exception('offline');
    if (refuses.contains(c.name)) throw const ItemRefused('too long');
    cards[c.id] = c;
  }

  @override
  Future<void> deleteCard(String id) async {
    if (offline) throw Exception('offline');
    cards.remove(id);
    checks.removeWhere((_, c) => c.cardId == id);
    rows.updateAll((_, s) => s.cardId == id ? s.onCard(null) : s);
  }

  @override
  Future<List<CardCheck>> fetchChecks() async => checks.values.toList();

  @override
  Future<void> upsertCheck(CardCheck c) async {
    if (offline) throw Exception('offline');
    if (!cards.containsKey(c.cardId)) throw const CardMissing();
    checks[c.key] = c;
  }

  @override
  Future<List<Subscription>> fetch() async {
    if (offline) throw Exception('offline');
    return rows.values.toList();
  }

  @override
  Future<void> upsert(Subscription s) async {
    if (offline) throw Exception('offline');
    tries++;
    if (refuses.contains(s.name)) throw const ItemRefused('too long');
    if (s.cardId != null && !cards.containsKey(s.cardId)) {
      throw const CardMissing();
    }
    // As the database does: an older edit never replaces a newer one.
    final had = rows[s.id]?.editedAt;
    if (had != null && (s.editedAt?.isBefore(had) ?? false)) return;
    rows[s.id] = s;
  }

  @override
  Future<void> delete(String id) async {
    if (offline) throw Exception('offline');
    rows.remove(id);
  }

  @override
  Future<String?> fetchCurrency() async => currency;

  @override
  Future<void> saveCurrency(String name) async {
    if (offline) throw Exception('offline');
    currency = name;
  }
}

Future<(AppStore, SharedPreferences)> _store(Map<String, Object> saved) async {
  SharedPreferences.setMockInitialValues(saved);
  final prefs = await SharedPreferences.getInstance();
  return (AppStore(prefs), prefs);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('one damaged item does not take the others with it', () async {
    final raw = [
      for (var i = 0; i < 9; i++) _item('Item $i').toJson(),
      {'id': 'x', 'name': 'Broken', 'anchor_date': 'not a date'},
    ];
    final (store, prefs) = await _store({'items_guest': jsonEncode(raw)});
    await store.open(null, null);
    expect(store.items, hasLength(9));
    expect(store.unreadable, 1);

    // Saving must not lose the original of the damaged one.
    await store.save(_item('New'));
    expect(prefs.getStringList('damaged_guest')!.single, contains('Broken'));

    // Opening again neither repeats it nor forgets to mention it.
    final again = AppStore(prefs);
    await again.open(null, null);
    expect(again.items, hasLength(10));
    expect(again.unreadable, 1);
    expect(prefs.getStringList('damaged_guest'), hasLength(1));
    await again.dismissUnreadable();
    expect(again.unreadable, 0);
  });

  test('text that is not a list at all is kept too', () async {
    final (store, prefs) = await _store({'items_guest': '[{"id":'});
    await store.open(null, null);
    await store.save(_item('New'));
    expect(prefs.getStringList('damaged_guest'), ['[{"id":']);
    expect(store.items, hasLength(1));
  });

  test('the list is complete only once the account has answered', () async {
    final (store, _) = await _store({});
    expect(store.complete, isFalse);
    await store.open(null, null);
    expect(store.complete, isTrue);

    final remote = _FakeRemote(offline: true);
    await store.open('me', remote);
    await store.sync();
    expect(store.complete, isFalse);
    remote.offline = false;
    await store.sync();
    expect(store.complete, isTrue);

    await store.saveAll([_item('One'), _item('Two')]);
    await store.sync();
    expect(remote.rows, hasLength(2));
  });

  test('a refused item does not stop the rest from syncing', () async {
    final (store, _) = await _store({});
    final remote = _FakeRemote(refuses: {'Bad'}, offline: true);
    await store.open('me', remote);
    await store.save(_item('Bad'));
    await store.save(_item('Good'));
    await store.sync();
    expect(store.syncFailed, isTrue);

    remote.offline = false;
    final elsewhere = _item('From my other phone');
    remote.rows[elsewhere.id] = elsewhere;
    await store.sync();
    expect(store.syncFailed, isFalse);
    expect(remote.rows.values.map((s) => s.name), contains('Good'));
    expect(store.items.map((s) => s.name), contains('From my other phone'));
    expect(store.refused.single.name, 'Bad');
    expect(store.hasUnsynced, isTrue);

    // Not sent again until it is edited.
    final before = remote.tries;
    await store.sync();
    expect(remote.tries, before);
    final bad = store.refused.single;
    await store.save(Subscription.fromJson({...bad.toJson(), 'name': 'Fixed'}));
    await store.sync();
    expect(store.refused, isEmpty);
    expect(remote.rows[bad.id]!.name, 'Fixed');
    expect(store.hasUnsynced, isFalse);
  });

  test('items added before signing in move into the account', () async {
    final (store, prefs) = await _store({
      'items_guest': jsonEncode([_item('Rent').toJson()]),
    });
    final remote = _FakeRemote();
    await store.open('me', remote);
    await store.sync();
    expect(remote.rows.values.single.name, 'Rent');
    expect(prefs.getString('items_guest'), isNull);
  });

  test('everything is there after signing out and on another phone', () async {
    final remote = _FakeRemote();
    final (first, prefs) = await _store({});
    await first.open('me', remote);
    await first.save(_item('Rent'));
    await first.setCurrency(Currency.usd);
    await first.sync();
    expect(first.hasUnsynced, isFalse);

    // Sign out: nothing stays behind on this phone.
    await first.open(null, null);
    await first.forget('me');
    expect(first.items, isEmpty);
    expect(prefs.getString('items_me'), isNull);

    // Another phone, never used before.
    final (second, _) = await _store({});
    expect(second.currency, Currency.inr);
    await second.open('me', remote);
    await second.sync();
    expect(second.items.single.name, 'Rent');
    expect(second.currency, Currency.usd);

    // A change there reaches the first phone when it signs in again.
    await second.save(
      Subscription.fromJson({
        ...second.items.single.toJson(),
        'name': 'New flat',
      }),
    );
    await second.sync();
    await first.open('me', remote);
    await first.sync();
    expect(first.items.single.name, 'New flat');
  });

  test('a new account takes the currency already in use', () async {
    final remote = _FakeRemote();
    final (store, _) = await _store({'currency': 'gbp'});
    await store.open('me', remote);
    await store.sync();
    expect(store.currency, Currency.gbp);
    expect(remote.currency, 'gbp');
  });

  test('an old offline edit does not undo a newer one', () async {
    final remote = _FakeRemote();
    final (store, _) = await _store({});
    await store.open('me', remote);
    await store.save(_item('Gym'));
    await store.sync();
    remote.offline = true;
    final mine = store.items.single;
    await store.save(Subscription.fromJson({...mine.toJson(), 'name': 'Old'}));
    await store.sync();

    // Meanwhile, another phone changes it later.
    remote.rows[mine.id] = Subscription.fromJson({
      ...mine.toJson(),
      'name': 'Newer',
    }).editedOn(DateTime.now().add(const Duration(minutes: 1)));
    remote.offline = false;
    await store.sync();
    expect(store.items.single.name, 'Newer');
    expect(store.hasUnsynced, isFalse);

    // Editing it here still works, even though this phone's clock is behind.
    await store.save(
      Subscription.fromJson({...store.items.single.toJson(), 'name': 'Mine'}),
    );
    await store.sync();
    expect(remote.rows[mine.id]!.name, 'Mine');
  });

  group('cards', () {
    final day = DateTime.utc(2027, 3, 14);
    PayCard card(String name) =>
        PayCard(id: AppStore.newId(), name: name, addedOn: day);

    /// A signed-in phone with Blue and Green, and Phone and Music on Blue.
    Future<(AppStore, _FakeRemote, SharedPreferences)> phone() async {
      final remote = _FakeRemote();
      final (store, prefs) = await _store({});
      await store.open('me', remote);
      await store.saveAll([_item('Phone'), _item('Music'), _item('Rent')]);
      final ids = {
        for (final s in store.items)
          if (s.name != 'Rent') s.id,
      };
      await store.saveCard(card('Green'));
      await store.saveCard(card('Blue'), items: ids);
      await store.check(store.cards.first.id, day, 5000);
      await store.sync();
      return (store, remote, prefs);
    }

    List<String> on(AppStore store, String? cardId) => [
      for (final s in store.items)
        if (s.cardId == cardId) s.name,
    ]..sort();

    test('nothing is written for someone without cards', () async {
      final (store, prefs) = await _store({});
      await store.open(null, null);
      await store.save(_item('Rent'));
      expect(prefs.getKeys().where((k) => k.contains('card')), isEmpty);
      expect(store.items.single.cardId, isNull);
    });

    test('cards, totals and their items reach another phone', () async {
      final (store, remote, _) = await phone();
      expect(store.hasUnsynced, isFalse);
      expect([for (final c in store.cards) c.name], ['Blue', 'Green']);
      final (other, _) = await _store({});
      await other.open('me', remote);
      await other.sync();
      final blue = other.cards.first;
      expect(on(other, blue.id), ['Music', 'Phone']);
      expect(other.checks.single.amountMinor, 5000);
    });

    test('a second total on the same day replaces the first', () async {
      final (store, remote, _) = await phone();
      final blue = store.cards.first.id;
      await store.check(blue, day, 0);
      await store.check(blue, day.add(const Duration(days: 7)), 6000);
      await store.sync();
      expect([for (final c in store.checks) c.amountMinor], [0, 6000]);
      expect(remote.checks, hasLength(2));
    });

    test('changing what is on a card never changes a total', () async {
      final (store, _, _) = await phone();
      final [blue, green] = [for (final c in store.cards) c.id];
      Subscription find(String name) =>
          store.items.firstWhere((s) => s.name == name);
      int planned(String id) => store.month(day).of(id)!.plannedMinor;
      expect(planned(blue), 200);

      await store.save(_item('Books').onCard(blue));
      expect(planned(blue), 300);
      final dearer = {...find('Books').toJson(), 'amount_minor': 400};
      await store.save(Subscription.fromJson(dearer));
      expect(planned(blue), 600);
      await store.putOnCard(find('Books').id, green);
      expect((planned(blue), planned(green)), (200, 400));

      final before = find('Music');
      await store.putOnCard(before.id, null);
      expect(planned(blue), 100);
      expect(on(store, null), ['Music', 'Rent']);
      await store.save(before); // Undo.
      expect(planned(blue), 200);

      await store.delete(before.id);
      expect(planned(blue), 100);
      await store.save(before); // Undo.
      await store.sync();
      expect(planned(blue), 200);
      expect(store.checks.single.amountMinor, 5000);
      expect(store.hasUnsynced, isFalse);
    });

    for (final withItems in [false, true]) {
      test('deleting a card, ${withItems ? 'with' : 'keeping'} its items, '
          'and undoing it', () async {
        final (store, remote, _) = await phone();
        final blue = store.cards.first.id;
        final gone = await store.deleteCard(blue, withItems: withItems);
        await store.sync();
        expect(store.cards.single.name, 'Green');
        expect(store.checks, isEmpty);
        expect(remote.checks, isEmpty);
        expect(on(store, null), [
          if (!withItems) ...['Music', 'Phone'],
          'Rent',
        ]);
        expect(remote.rows, hasLength(withItems ? 1 : 3));

        await store.putBack(gone!);
        await store.sync();
        expect(on(store, blue), ['Music', 'Phone']);
        expect(store.checks.single.amountMinor, 5000);
        expect(remote.cards, hasLength(2));
        expect(remote.checks, hasLength(1));
        expect(remote.rows.values.where((s) => s.cardId == blue).length, 2);
        expect(store.hasUnsynced, isFalse);
      });

      test('the same without a connection, ${withItems ? 'with' : 'keeping'} '
          'its items', () async {
        final (store, remote, prefs) = await phone();
        final blue = store.cards.first.id;
        remote.offline = true;
        final gone = await store.deleteCard(blue, withItems: withItems);
        await store.sync();
        // The app was closed and opened again before it could be sent.
        final again = AppStore(prefs);
        await again.open('me', remote);
        expect(again.cards.single.name, 'Green');
        expect(again.hasUnsynced, isTrue);

        await store.putBack(gone!);
        remote.offline = false;
        await store.sync();
        expect(on(store, blue), ['Music', 'Phone']);
        expect(remote.checks, hasLength(1));
        expect(store.hasUnsynced, isFalse);
      });
    }

    test('a guest keeps cards, items and totals together', () async {
      final (store, prefs) = await _store({});
      await store.open(null, null);
      await store.save(_item('Phone'));
      await store.save(_item('Rent'));
      final blue = card('Blue');
      final phoneId = store.items.first.id;
      await store.saveCard(blue, items: {phoneId});
      await store.check(blue.id, day, 700);

      final remote = _FakeRemote();
      await store.open('me', remote);
      await store.sync();
      final id = remote.cards.keys.single;
      expect(id, isNot(blue.id));
      expect(remote.checks.values.single.cardId, id);
      expect(on(store, id), ['Phone']);
      expect(on(store, null), ['Rent']);
      expect(prefs.getString('cards_guest'), isNull);
      expect(store.hasUnsynced, isFalse);

      // Sign out leaves nothing behind.
      await store.open(null, null);
      await store.forget('me');
      expect(store.cards, isEmpty);
      expect(prefs.getKeys().where((k) => k.contains('card')), isEmpty);
    });

    test('a card deleted on another phone lets its items go', () async {
      final (store, remote, _) = await phone();
      final blue = store.cards.first.id;
      await remote.deleteCard(blue);
      final music = store.items.firstWhere((s) => s.name == 'Music');
      await store.check(blue, day, 1);
      await store.save(
        Subscription.fromJson({...music.toJson(), 'amount_minor': 900}),
      );
      await store.sync();
      await store.sync();
      expect(store.refused, isEmpty);
      expect(store.checks, isEmpty);
      expect(on(store, null), ['Music', 'Phone', 'Rent']);
      expect(remote.rows[music.id]!.amountMinor, 900);
      expect(store.hasUnsynced, isFalse);
    });

    test('a refused card does not hold up or lose its items', () async {
      final remote = _FakeRemote(refuses: {'Bad'});
      final (store, _) = await _store({});
      await store.open('me', remote);
      await store.saveAll([_item('Phone'), _item('Rent')]);
      final bad = card('Bad');
      await store.saveCard(bad, items: {store.items.first.id});
      await store.save(_item('Later'));
      await store.sync();
      expect(remote.rows.values.map((s) => s.name), contains('Later'));
      expect(on(store, bad.id), ['Phone']);

      final fixed = {...store.cards.single.toJson(), 'name': 'Good'};
      await store.saveCard(PayCard.fromJson(fixed));
      await store.sync();
      expect(remote.rows.values.where((s) => s.cardId == bad.id).length, 1);
      expect(store.hasUnsynced, isFalse);
    });

    test('a damaged card or total is set aside, not lost', () async {
      final blue = card('Blue');
      final check = CardCheck(cardId: blue.id, day: day, amountMinor: 5);
      final (store, prefs) = await _store({
        'cards_guest': jsonEncode({
          'cards': [
            blue.toJson(),
            {'id': 'x', 'name': 'Torn'},
          ],
          'checks': [
            check.toJson(),
            {'card_id': 'x', 'checked_on': '?'},
          ],
          'dirty_cards': <String>[],
          'deleted_cards': <String>[],
          'dirty_checks': <String>[],
        }),
      });
      await store.open(null, null);
      expect(store.cards.single.name, 'Blue');
      expect(store.checks.single.amountMinor, 5);
      expect(store.unreadable, 2);
      expect(prefs.getStringList('damaged_guest')!.first, contains('Torn'));

      final (broken, saved) = await _store({'cards_guest': '{"cards":'});
      await broken.open(null, null);
      expect(broken.unreadable, 1);
      expect(saved.getStringList('damaged_guest'), ['{"cards":']);
    });

    test('a missing card is told apart from a refused item', () {
      Object what(String code, String message) => SupabaseRemote.translate(
        PostgrestException(message: message, code: code),
      );
      expect(
        what('23503', 'violates foreign key "subscriptions_card_fkey"'),
        isA<CardMissing>(),
      );
      expect(
        what('23503', 'violates foreign key "subscriptions_user_id_fkey"'),
        isA<ItemRefused>(),
      );
      expect(what('503', 'busy'), isA<PostgrestException>());
    });
  });

  test('which database errors are about the item itself', () {
    expect(SupabaseRemote.isRefusal('23514'), isTrue);
    expect(SupabaseRemote.isRefusal('22001'), isTrue);
    expect(SupabaseRemote.isRefusal('42501'), isTrue);
    expect(SupabaseRemote.isRefusal('PGRST301'), isFalse); // Signed out.
    expect(SupabaseRemote.isRefusal('503'), isFalse);
    expect(SupabaseRemote.isRefusal(null), isFalse);
  });
}
