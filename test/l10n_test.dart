import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/group_state.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/l10n/app_localizations.dart';
import 'package:teili/storage/settings_store.dart';
import 'package:teili/ui/activity_text.dart';
import 'package:teili/ui/format.dart';

void main() {
  final de = lookupAppLocalizations(const Locale('de'));
  final en = lookupAppLocalizations(const Locale('en'));
  setUpAll(() async {
    await initializeDateFormatting('de');
    await initializeDateFormatting('en');
  });

  test('days are named in German', () {
    final now = DateTime(2026, 12, 10, 16);
    expect(formatDay(DateTime(2026, 12, 10, 1), de, now: now), 'Heute');
    expect(formatDay(DateTime(2026, 12, 9, 23), de, now: now), 'Gestern');
    expect(formatDay(DateTime(2026, 12, 7), de, now: now), 'Mo., 7. Dez.');
    expect(formatDate(DateTime(2026, 12, 10), de), 'Do., 10. Dez. 2026');
  });

  test('date ranges in German', () {
    final d = DateTime(2026, 12, 10, 18);
    expect(formatDateRange(d, d, de), '10. Dez. 2026');
    expect(formatDateRange(DateTime(2026, 12, 7), d, de), '7. – 10. Dez. 2026');
    expect(
      formatDateRange(DateTime(2026, 11, 28), d, de),
      '28. Nov. – 10. Dez. 2026',
    );
  });

  test('money uses a decimal comma in German and keeps the code', () {
    expect(formatMoney(1250, 'EUR', de), '12,50 EUR');
    expect(formatMoney(-4050, 'EUR', de), '-40,50 EUR');
    expect(formatMoney(1250, 'EUR', en), '12.50 EUR');
    expect(parseMoney('12,50'), 1250);
    expect(parseMoney('12.50'), 1250);
  });

  test('history entries read in German', () async {
    final alice = await Identity.generate();
    final g = await GroupReplica.found(
      creator: alice,
      name: 'Trip',
      creatorName: 'Alice',
    );
    await g.append(alice, EventType.expenseAdded, {
      'expenseId': 'dinner',
      'title': 'Essen',
      'amount': 4500,
      'payer': alice.publicKeyHex,
      'participants': [alice.publicKeyHex],
      'date': DateTime(2026, 12, 9, 20).millisecondsSinceEpoch,
    });
    final s = g.state;
    expect(
      describeActivity(s.history.first, s, de),
      'Alice hat die Gruppe erstellt',
    );
    expect(
      describeActivity(s.history.last, s, de),
      'Alice hat Essen hinzugefügt (45,00 EUR)',
    );
  });

  test('a bill for one person names them, more are counted', () async {
    final alice = await Identity.generate();
    final bob = await Identity.generate();
    final g = await GroupReplica.found(
      creator: alice,
      name: 'Trip',
      creatorName: 'Alice',
    );
    await g.append(bob, EventType.memberJoined, {
      'name': 'Bob',
      'invitedBy': alice.publicKeyHex,
    }, minLamport: g.maxLamport + 1);
    Future<void> bill(String id, List<String> who, {Map? percent}) =>
        g.append(alice, EventType.expenseAdded, {
          'expenseId': id,
          'title': id,
          'amount': 1000,
          'payer': alice.publicKeyHex,
          'participants': who..sort(),
          'percentages': ?percent,
          'date': DateTime(2026, 12, 9).millisecondsSinceEpoch,
        });
    await bill('one', [bob.publicKeyHex]);
    await bill('two', [alice.publicKeyHex, bob.publicKeyHex]);
    await bill('pct', [bob.publicKeyHex], percent: {bob.publicKeyHex: 10000});
    await bill(
      'pct2',
      [alice.publicKeyHex, bob.publicKeyHex],
      percent: {alice.publicKeyHex: 7000, bob.publicKeyHex: 3000},
    );
    final s = g.state;
    Expense e(String id) => s.expenses.firstWhere((e) => e.id == id);
    expect(billSplitText(e('one'), s, en), 'for Bob');
    expect(billSplitText(e('one'), s, de), 'für Bob');
    expect(billSplitText(e('two'), s, en), 'split 2 ways');
    expect(billSplitText(e('two'), s, de), 'auf 2 Personen aufgeteilt');
    expect(billSplitText(e('pct'), s, en), 'for Bob');
    expect(billSplitText(e('pct2'), s, en), 'split by percentage');
    expect(billSplitText(e('pct2'), s, de), 'nach Prozent aufgeteilt');
  });

  test('the language setting round-trips', () async {
    final dir = await Directory.systemTemp.createTemp('teili_l10n');
    addTearDown(() => dir.delete(recursive: true));
    final store = SettingsStore(dir);
    expect(await store.language(), isNull);
    await store.setLanguage('de');
    expect(await store.language(), 'de');
    await store.setLanguage('en');
    expect(await store.language(), 'en');
    await store.setNotifications(true, 'me');
    await store.setLanguage(null);
    expect(await store.language(), isNull);
    expect(await store.notificationsEnabled(), isTrue);
  });

  test('every English text has a German translation', () {
    Map<String, Object?> keys(String file) =>
        (jsonDecode(File('lib/l10n/$file').readAsStringSync()) as Map)
            .cast<String, Object?>()
          ..removeWhere((k, _) => k.startsWith('@'));
    final english = keys('app_en.arb').keys.toSet();
    final german = keys('app_de.arb').keys.toSet();
    expect(english.difference(german), isEmpty);
    expect(german.difference(english), isEmpty);
  });
}
