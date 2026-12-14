// Starts Teili with demo groups for the store screenshots.
//
// Build and install it on an emulator that has no Teili yet:
//   flutter build apk --debug -t tool/store_screenshots/demo_main.dart \
//     --dart-define=DEMO_LANG=de
// On first start it creates the user, three groups with made-up members and
// bills, and sets the app language. The groups are Wi-Fi only, so nothing is
// sent to the Nostr relays. Clear the app data before switching DEMO_LANG.

import 'package:material_ui/material_ui.dart';
import 'package:teili/background/background_check.dart';
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/main.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';

const _lang = String.fromEnvironment('DEMO_LANG', defaultValue: 'en');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  BackgroundCheck.initialize().ignore();
  await _seed();
  final app = AppController();
  await app.loadAppearance();
  app.init();
  runApp(TeiliApp(app: app));
}

class _Text {
  const _Text(this.en, this.de);
  final String en;
  final String de;
  String get s => _lang == 'de' ? de : en;
}

/// Fixed seeds, so every member keeps the same avatar between runs.
Future<Identity> _person(int n) =>
    Identity.fromSeed(List<int>.generate(32, (i) => (n * 37 + i * 11) % 256));

int _ms(int month, int day, [int hour = 12]) =>
    DateTime(2026, month, day, hour).millisecondsSinceEpoch;

Future<void> _seed() async {
  final groups = GroupStore();
  if ((await groups.loadAll()).isNotEmpty) return;

  final ids = const IdentityStore();
  // Seeds picked for six different animals: otter, red panda, hedgehog,
  // fox, deer and bear.
  final me = await _person(39);
  await ids.save(me);
  final names = _lang == 'de'
      ? ['Lena', 'Jonas', 'Mia', 'Tim', 'Mama', 'Papa']
      : ['Emma', 'Liam', 'Sophie', 'Noah', 'Mom', 'Dad'];
  await ids.setDisplayName(names[0]);
  await SettingsStore().setLanguage(_lang);

  final p1 = await _person(34);
  final p2 = await _person(52);
  final p3 = await _person(58);
  final mom = await _person(48);
  final dad = await _person(45);

  var counter = 0;
  Future<GroupReplica> group(
    String name,
    List<(Identity, String)> others,
  ) async {
    final g = await GroupReplica.found(
      creator: me,
      name: name,
      creatorName: names[0],
    );
    await g.append(me, EventType.groupSettings, {'nostrRelays': <String>[]});
    for (final (who, n) in others) {
      await g.append(who, EventType.memberJoined, {
        'name': n,
        'invitedBy': me.publicKeyHex,
        'lightningAddress': '',
      });
      g.handledJoinPrompts.add(who.publicKeyHex);
    }
    return g;
  }

  Future<void> bill(
    GroupReplica g,
    Identity author,
    String title,
    int amount,
    Identity payer,
    List<Identity> people,
    int date, {
    Map<Identity, int>? percent,
    bool settlement = false,
  }) => g.append(author, EventType.expenseAdded, {
    'expenseId': 'demo${counter++}',
    'title': title,
    'amount': amount,
    'payer': payer.publicKeyHex,
    'participants': [for (final p in people) p.publicKeyHex],
    if (percent != null)
      'percentages': {
        for (final e in percent.entries) e.key.publicKeyHex: e.value * 100,
      },
    'date': date,
    if (settlement) 'settlement': true,
  });

  // A holiday with four friends: open balances, a percentage split.
  final trip = await group(const _Text('Lake Garda 2026', 'Gardasee 2026').s, [
    (p1, names[1]),
    (p2, names[2]),
    (p3, names[3]),
  ]);
  final all = [me, p1, p2, p3];
  await bill(
    trip,
    me,
    const _Text('Holiday flat', 'Ferienwohnung').s,
    84000,
    me,
    all,
    _ms(8, 8, 15),
  );
  await bill(
    trip,
    p1,
    const _Text('Fuel', 'Tanken').s,
    7840,
    p1,
    all,
    _ms(8, 8, 11),
  );
  await bill(
    trip,
    p2,
    const _Text('Supermarket', 'Supermarkt').s,
    12640,
    p2,
    all,
    _ms(8, 9, 10),
  );
  await bill(
    trip,
    p3,
    const _Text('Boat hire', 'Bootsverleih').s,
    18000,
    p3,
    all,
    _ms(8, 10, 14),
    percent: {me: 40, p1: 20, p2: 20, p3: 20},
  );
  await bill(
    trip,
    me,
    const _Text('Pizza at the harbour', 'Pizza am Hafen').s,
    9240,
    me,
    all,
    _ms(8, 10, 20),
  );
  await bill(trip, p2, const _Text('Ice cream', 'Eis').s, 1860, p2, [
    me,
    p2,
    p3,
  ], _ms(8, 11, 16));
  await bill(
    trip,
    p1,
    const _Text('Cable car Monte Baldo', 'Seilbahn Monte Baldo').s,
    12800,
    p1,
    all,
    _ms(8, 12, 10),
  );
  await bill(trip, p3, '', 5000, p3, [me], _ms(8, 12, 18), settlement: true);
  await groups.save(trip);

  // A shared kitchen where everyone is even: shows the settled-up badge.
  final flat = await group(const _Text('Flat 3B', 'WG Küche').s, [
    (p1, names[1]),
    (p2, names[2]),
  ]);
  await bill(
    flat,
    p1,
    const _Text('Cleaning supplies', 'Putzmittel').s,
    2340,
    p1,
    [me, p1, p2],
    _ms(11, 28),
  );
  await bill(
    flat,
    me,
    const _Text('Coffee beans', 'Kaffeebohnen').s,
    1890,
    me,
    [me, p1, p2],
    _ms(12, 2),
  );
  await bill(flat, p2, '', 480, p2, [me], _ms(12, 3), settlement: true);
  await bill(flat, p2, '', 930, p2, [p1], _ms(12, 3), settlement: true);
  await groups.save(flat);

  // Family: a present bought together, not settled yet.
  final family = await group(const _Text('Family', 'Familie').s, [
    (mom, names[4]),
    (dad, names[5]),
  ]);
  await bill(
    family,
    mom,
    const _Text("Grandma's birthday present", 'Geschenk für Oma').s,
    9000,
    mom,
    [me, mom, dad],
    _ms(12, 6),
  );
  await bill(
    family,
    me,
    const _Text('Christmas tree', 'Weihnachtsbaum').s,
    6000,
    me,
    [me, mom, dad],
    _ms(12, 12),
  );
  await groups.save(family);
}
