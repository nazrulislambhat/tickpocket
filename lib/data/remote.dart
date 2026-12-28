import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/billing.dart';
import '../core/cards.dart';

/// The database will never accept this item as it is, so trying again without
/// a change is pointless. Being offline or signed out is not this.
class ItemRefused implements Exception {
  const ItemRefused(this.reason);
  final String reason;

  @override
  String toString() => 'ItemRefused: $reason';
}

/// The card this points to is not in the account, for example because it was
/// deleted on another phone.
class CardMissing implements Exception {
  const CardMissing();
}

abstract interface class Remote {
  Future<List<Subscription>> fetch();
  Future<void> upsert(Subscription s);
  Future<void> delete(String id);

  Future<List<PayCard>> fetchCards();
  Future<void> upsertCard(PayCard c);

  /// Its totals go with it, and its items stay without a card.
  Future<void> deleteCard(String id);

  Future<List<CardCheck>> fetchChecks();
  Future<void> upsertCheck(CardCheck c);

  /// The currency saved in the account, or null if there is none yet.
  Future<String?> fetchCurrency();
  Future<void> saveCurrency(String name);
}

/// Row-level security limits every call to the signed-in user's rows, and the
/// database fills in user_id itself.
class SupabaseRemote implements Remote {
  SupabaseRemote(this._client);
  final SupabaseClient _client;

  static const _table = 'subscriptions';
  static const _timeout = Duration(seconds: 15);

  /// Errors about the item itself: bad values (22), broken limits (23), not
  /// allowed (42501) and too large (413).
  static bool isRefusal(String? code) =>
      code != null &&
      (code == '42501' ||
          code == '413' ||
          (code.length == 5 &&
              (code.startsWith('22') || code.startsWith('23'))));

  /// The database's error, in the app's words.
  static Exception translate(PostgrestException e) =>
      e.code == '23503' && e.message.contains('_card_fkey')
      ? const CardMissing()
      : isRefusal(e.code)
      ? ItemRefused(e.message)
      : e;

  static List<T> _parse<T>(
    List<Map<String, dynamic>> rows,
    T Function(Map<String, dynamic>) read,
  ) {
    final out = <T>[];
    for (final r in rows) {
      try {
        out.add(read(r));
      } catch (e) {
        // Left alone on the server; the rest of the list still arrives.
        debugPrint('Skipping an unreadable row: $e');
      }
    }
    return out;
  }

  Future<void> _upsert(String table, Map<String, Object?> row) async {
    try {
      await _client.from(table).upsert(row).timeout(_timeout);
    } on PostgrestException catch (e) {
      throw translate(e);
    }
  }

  @override
  Future<List<Subscription>> fetch() async => _parse(
    await _client.from(_table).select().timeout(_timeout),
    Subscription.fromJson,
  );

  @override
  Future<void> upsert(Subscription s) => _upsert(_table, s.toJson());

  @override
  Future<void> delete(String id) async {
    await _client.from(_table).delete().eq('id', id).timeout(_timeout);
  }

  @override
  Future<List<PayCard>> fetchCards() async => _parse(
    await _client.from('cards').select().timeout(_timeout),
    PayCard.fromJson,
  );

  @override
  Future<void> upsertCard(PayCard c) => _upsert('cards', c.toJson());

  @override
  Future<void> deleteCard(String id) async {
    await _client.from('cards').delete().eq('id', id).timeout(_timeout);
  }

  /// In pages: a card adds a total every week, and the database sends at most
  /// 1,000 rows at a time.
  @override
  Future<List<CardCheck>> fetchChecks() async {
    const page = 500;
    final rows = <Map<String, dynamic>>[];
    while (true) {
      final next = await _client
          .from('card_checks')
          .select()
          .order('card_id')
          .order('checked_on')
          .range(rows.length, rows.length + page - 1)
          .timeout(_timeout);
      rows.addAll(next);
      if (next.length < page) return _parse(rows, CardCheck.fromJson);
    }
  }

  @override
  Future<void> upsertCheck(CardCheck c) => _upsert('card_checks', c.toJson());

  @override
  Future<String?> fetchCurrency() async {
    final row = await _client
        .from('settings')
        .select('currency')
        .maybeSingle()
        .timeout(_timeout);
    return row?['currency'] as String?;
  }

  @override
  Future<void> saveCurrency(String name) => _client
      .from('settings')
      .upsert({'user_id': _client.auth.currentUser!.id, 'currency': name})
      .timeout(_timeout);
}
