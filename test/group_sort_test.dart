import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/l10n/app_localizations.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';
import 'package:teili/ui/group_screen.dart';
import 'package:teili/ui/home_screen.dart';

void main() {
  late Directory dir;
  late AppController app;
  var clock = 1000;

  AppController controller() => AppController(
    identityStore: const IdentityStore(),
    groupStore: GroupStore(dir),
    settingsStore: SettingsStore(dir),
    backgroundSync: false,
  );

  setUp(() async {
    clock = 1000;
    GroupReplica.now = () => clock;
    FlutterSecureStorage.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('teili-sort');
    app = controller()..me = await Identity.generate();
    await app.setDisplayName('Emma');
  });
  tearDown(() async {
    GroupReplica.now = () => DateTime.now().millisecondsSinceEpoch;
    await dir.delete(recursive: true);
  });

  /// Groups made one after the other, the last one newest.
  Future<Map<String, GroupReplica>> made(List<String> names) async {
    final out = <String, GroupReplica>{};
    for (final n in names) {
      clock += 1000;
      out[n] = await app.createGroup(n, 'EUR');
    }
    return out;
  }

  List<String> order() => [for (final g in app.groups) g.state.name];

  test('the default is the latest change', () async {
    await made(['Zoo', 'Äpfel', 'berlin']);
    expect(app.groupOrder, GroupOrder.latest);
    expect(order(), ['berlin', 'Äpfel', 'Zoo']);
  });

  test('by name ignores case and sorts umlauts like their letter', () async {
    await made(['Zoo', 'Öl', 'berlin', 'Äpfel', 'Ober', 'alpha']);
    await app.setGroupOrder(GroupOrder.name);
    expect(order(), ['alpha', 'Äpfel', 'berlin', 'Ober', 'Öl', 'Zoo']);
  });

  test('the same name goes by id, so the order is stable', () async {
    final g = await made(['Trip', 'trip']);
    await app.setGroupOrder(GroupOrder.name);
    final ids = [g['Trip']!.groupId, g['trip']!.groupId]..sort();
    expect([for (final x in app.groups) x.groupId], ids);
  });

  test('favorites first, each part by latest change', () async {
    final g = await made(['A', 'B', 'C', 'D']);
    await app.setFavorite(g['A']!.groupId, true);
    await app.setFavorite(g['C']!.groupId, true);
    await app.setGroupOrder(GroupOrder.favorites);
    expect(order(), ['C', 'A', 'D', 'B']);
    // The favorite mark does not change the default order.
    await app.setGroupOrder(GroupOrder.latest);
    expect(order(), ['D', 'C', 'B', 'A']);
  });

  test('the order and favorites are remembered on this phone', () async {
    final g = await made(['A', 'B']);
    await app.setGroupOrder(GroupOrder.favorites);
    await app.setFavorite(g['A']!.groupId, true);
    final again = controller();
    await again.init();
    expect(again.groupOrder, GroupOrder.favorites);
    expect(again.favorites, {g['A']!.groupId});
    expect(again.groups.map((x) => x.state.name), ['A', 'B']);
    // Back to the default, which is stored as nothing.
    await again.setGroupOrder(GroupOrder.latest);
    final third = controller();
    await third.init();
    expect(third.groupOrder, GroupOrder.latest);
  });

  test('favorites are not in the group, so never synced', () async {
    final g = await made(['A']);
    final before = g['A']!.events.length;
    await app.setFavorite(g['A']!.groupId, true);
    expect(g['A']!.events.length, before);
    expect(g['A']!.toJson().toString(), isNot(contains('favorite')));
  });

  test('a group that fails to load once keeps its mark', () async {
    final g = await made(['A', 'B']);
    final a = g['A']!.groupId, b = g['B']!.groupId;
    await app.setFavorite(a, true);
    final file = dir
        .listSync(recursive: true)
        .whereType<File>()
        .firstWhere((f) => f.path.endsWith('$a.json'));
    final good = await file.readAsString();
    // One start, A's file cannot be read, and B is marked meanwhile.
    await file.writeAsString('{broken');
    final once = controller();
    await once.init();
    expect(once.groups.map((x) => x.groupId), [b]);
    await once.setFavorite(b, true);
    await file.writeAsString(good);
    final again = controller();
    await again.init();
    expect(again.favorites, {a, b});
    expect(again.isFavorite(a), isTrue);
  });

  test('deleting a group removes its mark', () async {
    final g = await made(['A', 'B']);
    await app.setFavorite(g['A']!.groupId, true);
    await app.deleteGroupLocally(g['A']!.groupId);
    expect(app.favorites, isEmpty);
    expect(await SettingsStore(dir).favorites(), isEmpty);
  });

  Future<void> show(WidgetTester t, Widget home, {String locale = 'en'}) async {
    await t.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('the sort control shows from two groups on', (t) async {
    await t.runAsync(() => made(['A']));
    await show(t, HomeScreen(app: app));
    expect(find.byTooltip('Sort groups'), findsNothing);
    await t.runAsync(() => made(['B']));
    await t.pumpAndSettle();
    expect(find.byTooltip('Sort groups'), findsOneWidget);
  });

  testWidgets('the menu marks the current order and changes it', (t) async {
    await t.runAsync(() => made(['Beta', 'Alpha', 'Gamma']));
    await show(t, HomeScreen(app: app));
    double top(String name) => t.getRect(find.text(name)).top;
    expect(top('Gamma'), lessThan(top('Alpha')));
    await t.tap(find.byTooltip('Sort groups'));
    await t.pumpAndSettle();
    final latest = t.widget<CheckedPopupMenuItem<GroupOrder>>(
      find.widgetWithText(CheckedPopupMenuItem<GroupOrder>, 'Latest change'),
    );
    expect(latest.checked, isTrue);
    expect(find.text('Favorites'), findsOneWidget);
    await t.tap(find.text('Name'));
    await t.pumpAndSettle();
    expect(app.groupOrder, GroupOrder.name);
    expect(top('Alpha'), lessThan(top('Beta')));
    expect(top('Beta'), lessThan(top('Gamma')));
  });

  testWidgets('a long press marks a favorite with a star on its card', (
    t,
  ) async {
    await t.runAsync(() => made(['Alpha', 'Beta']));
    await show(t, HomeScreen(app: app));
    double height(String name) => t
        .getRect(
          find.ancestor(of: find.text(name), matching: find.byType(Card)),
        )
        .height;
    final before = height('Alpha');
    expect(find.byIcon(Icons.star_rounded), findsNothing);
    final semantics = t.ensureSemantics();
    await t.longPress(find.text('Alpha'));
    await t.pumpAndSettle();
    expect(find.text('Added to favorites'), findsOneWidget);
    expect(app.favorites, hasLength(1));
    expect(find.byIcon(Icons.star_rounded), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Favorite')), findsWidgets);
    // The star sits before the name and keeps the card height.
    expect(
      t.getRect(find.byIcon(Icons.star_rounded)).right,
      lessThanOrEqualTo(t.getRect(find.text('Alpha')).left),
    );
    expect(height('Alpha'), before);
    expect(height('Beta'), before);
    semantics.dispose();
    await t.longPress(find.text('Alpha'));
    await t.pumpAndSettle();
    expect(app.favorites, isEmpty);
    expect(find.byIcon(Icons.star_rounded), findsNothing);
  });

  testWidgets('the group menu adds and removes the favorite', (t) async {
    final g = (await t.runAsync(() => made(['Alpha'])))!['Alpha']!;
    await show(t, GroupScreen(app: app, groupId: g.groupId));
    await t.tap(find.byType(PopupMenuButton<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('Add to favorites'));
    await t.pumpAndSettle();
    expect(app.isFavorite(g.groupId), isTrue);
    await t.tap(find.byType(PopupMenuButton<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('Remove from favorites'));
    await t.pumpAndSettle();
    expect(app.isFavorite(g.groupId), isFalse);
  });

  testWidgets('German, 360 dp and large text leave room for it all', (t) async {
    final g = await t.runAsync(
      () => made(['Ein sehr langer Gruppenname für die Probe', 'Kurz']),
    );
    await t.runAsync(() => app.setFavorite(g!.values.first.groupId, true));
    t.view.physicalSize = const Size(360 * 3, 2400);
    t.view.devicePixelRatio = 3;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await show(t, HomeScreen(app: app), locale: 'de');
    expect(t.takeException(), isNull);
    expect(find.byTooltip('Gruppen sortieren'), findsOneWidget);
    await t.tap(find.byTooltip('Gruppen sortieren'));
    await t.pumpAndSettle();
    expect(find.text('Letzte Änderung'), findsOneWidget);
    expect(find.text('Favoriten'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
