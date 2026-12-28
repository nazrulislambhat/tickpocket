// The real app with a few items, for .github/workflows/device.yml. Some of them
// have a reminder due in the next few minutes. Never part of the published app.
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tickpocket/core/billing.dart';
import 'package:tickpocket/core/cards.dart';
import 'package:tickpocket/data/store.dart';
import 'package:tickpocket/main.dart' as app;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  if (kIsWeb) {
    await _month(prefs);
    return app.main();
  }
  if (prefs.getString('items_guest') == null) {
    final now = DateTime.now();
    final soon = now.add(const Duration(minutes: 2));
    Subscription item(String name, int price, int days, List<int> reminders) =>
        Subscription(
          id: AppStore.newId(),
          name: name,
          amountMinor: price,
          cycle: BillingCycle.monthly,
          anchor: dateOnly(soon).add(Duration(days: days)),
          color: neutralTile,
          reminders: reminders,
          minuteOfDay: soon.hour * 60 + soon.minute,
        );
    await prefs.setString(
      'items_guest',
      jsonEncode([
        item('Figma', 125000, 2, [2880]).toJson(),
        item('Car insurance', 1420000, 3, [4320 - 3]).toJson(),
        item('Gym', 149900, 5, [7200 - 8]).toJson(),
      ]),
    );
  }
  await app.main();
}

/// A whole month for tool/web_check.mjs, which pretends it is March 2026.
/// "?empty" starts with nothing.
Future<void> _month(SharedPreferences prefs) async {
  if (Uri.base.hasQuery || prefs.getString('items_guest') != null) return;
  DateTime march(int day) => DateTime.utc(2026, 3, day);
  final store = AppStore(prefs);
  await store.open(null, null);
  final blue = PayCard(
    id: AppStore.newId(),
    name: 'Blue card',
    addedOn: DateTime.utc(2026, 2, 2),
  );
  final green = PayCard(
    id: AppStore.newId(),
    name: 'Green card',
    addedOn: DateTime.utc(2026, 2, 2),
  );
  await store.saveCard(blue);
  await store.saveCard(green);
  for (final (name, rupees, day, card) in [
    ('Rent', 18000, 1, null),
    ('Electricity', 1200, 5, null),
    ('Gym', 1499, 9, blue.id),
    ('Broadband', 999, 12, blue.id),
    ('Car loan', 9500, 15, null),
    ('Music', 119, 19, blue.id),
    ('Phone', 399, 22, blue.id),
  ]) {
    await store.save(
      Subscription(
        id: AppStore.newId(),
        name: name,
        amountMinor: rupees * 100,
        cycle: BillingCycle.monthly,
        anchor: march(day),
        color: neutralTile,
        reminders: const [2880, 0],
        cardId: card,
      ),
    );
  }
  await store.check(blue.id, march(1), 120000);
  await store.check(green.id, march(1), 0);
}
