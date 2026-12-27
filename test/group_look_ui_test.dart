import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/group_state.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/l10n/app_localizations.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';
import 'package:teili/ui/group_look.dart';
import 'package:teili/ui/group_screen.dart';

void main() {
  late Directory dir;
  late AppController app;
  late GroupReplica g;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('teili-look');
    app = AppController(
      identityStore: const IdentityStore(),
      groupStore: GroupStore(dir),
      settingsStore: SettingsStore(dir),
      backgroundSync: false,
    )..me = await Identity.generate();
    await app.setDisplayName('Emma');
    g = await app.createGroup('Trip', 'EUR', type: GroupType.travel);
  });
  tearDown(() => dir.delete(recursive: true));

  Future<void> show(WidgetTester t, Widget home) async {
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    );
    await t.pumpAndSettle();
  }

  Color? ownSwatch(WidgetTester t) {
    final box = t.widget<Container>(
      find.descendant(
        of: find.byTooltip('Colour of the kind'),
        matching: find.byType(Container),
      ),
    );
    return (box.decoration! as BoxDecoration).color;
  }

  testWidgets('Other shows no colour before the group has an id', (t) async {
    Widget picker(String id) => Scaffold(
      body: GroupTypePicker(
        groupId: id,
        type: GroupType.other,
        color: null,
        onChanged: (_, _) {},
      ),
    );
    await show(t, picker(''));
    final theme = Theme.of(t.element(find.byType(GroupTypePicker)));
    expect(ownSwatch(t), theme.colorScheme.surfaceContainerHighest);
    await show(t, picker('abc'));
    expect(
      ownSwatch(t),
      GroupTint.of(
        GroupColor.fromId('abc'),
        theme.brightness,
        theme.colorScheme.surface,
      ).tint,
    );
  });

  testWidgets('without a way to shrink pictures, none can be chosen', (
    t,
  ) async {
    final before = canSharePictures;
    addTearDown(() => canSharePictures = before);
    canSharePictures = false;
    await show(t, GroupLookScreen(app: app, groupId: g.groupId));
    await t.scrollUntilVisible(find.text('Background picture'), 100);
    expect(find.text('Choose from gallery'), findsNothing);
    expect(find.text('Take a photo'), findsNothing);
    canSharePictures = true;
    await show(t, GroupLookScreen(app: app, groupId: g.groupId));
    await t.scrollUntilVisible(find.text('Choose from gallery'), 100);
    expect(find.text('Choose from gallery'), findsOneWidget);
  });

  testWidgets('the last bill can be scrolled into view under the header', (
    t,
  ) async {
    await t.runAsync(() async {
      for (var i = 0; i < 30; i++) {
        await app.addExpense(
          g,
          title: 'Bill $i',
          amount: 100 + i,
          payer: app.me.publicKeyHex,
          participants: [app.me.publicKeyHex],
          date: DateTime(2026, 12, 1 + i % 20),
        );
      }
    });
    await show(t, GroupScreen(app: app, groupId: g.groupId));
    // The oldest bill is at the end of the list.
    for (var i = 0; i < 20; i++) {
      await t.drag(find.byType(NestedScrollView), const Offset(0, -600));
      await t.pumpAndSettle();
    }
    final screen = t.view.physicalSize / t.view.devicePixelRatio;
    final bills = find.textContaining(RegExp(r'^Bill \d+$'));
    final bottoms = [
      for (final e in bills.evaluate())
        t.getRect(find.byWidget(e.widget)).bottom,
    ]..sort();
    // The last bill is fully visible and clears the room left for the
    // add button at the end of the list.
    expect(bottoms.last, lessThanOrEqualTo(screen.height - 88));
    expect(find.text('Bill 0'), findsOneWidget);
    expect(find.text('Bill 20'), findsOneWidget);
  });

  testWidgets(
    'the header shows the kind by its icon and tells screen readers',
    (t) async {
      final semantics = t.ensureSemantics();
      await show(t, GroupScreen(app: app, groupId: g.groupId));
      expect(find.text('Travel'), findsNothing);
      expect(find.bySemanticsLabel('Travel'), findsOneWidget);
      expect(find.text('Total'), findsOneWidget);
      semantics.dispose();
    },
  );
}
