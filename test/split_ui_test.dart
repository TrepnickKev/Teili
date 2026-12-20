import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/core/split.dart';
import 'package:teili/l10n/app_localizations.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';
import 'package:teili/ui/add_expense_screen.dart';
import 'package:teili/ui/group_screen.dart';

void main() {
  late Directory dir;
  late AppController app;
  late GroupReplica g;
  late String me, bob;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('teili-split');
    app = AppController(
      identityStore: const IdentityStore(),
      groupStore: GroupStore(dir),
      settingsStore: SettingsStore(dir),
    )..me = await Identity.generate();
    me = app.me.publicKeyHex;
    await app.setDisplayName('Emma');
    g = await app.createGroup('Family', 'EUR');
    final b = await Identity.generate();
    bob = b.publicKeyHex;
    await g.append(b, EventType.memberJoined, {'name': 'Bob', 'invitedBy': me});
  });
  tearDown(() => dir.delete(recursive: true));

  Future<void> show(WidgetTester t, Widget home) async {
    await t.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    );
    await t.pumpAndSettle();
  }

  Finder save() => find.widgetWithText(TextButton, 'Save');
  bool saveEnabled(WidgetTester t) =>
      t.widget<TextButton>(save()).onPressed != null;

  /// Waits for a save to reach the group.
  Future<void> settle(WidgetTester t, bool Function() done) async {
    await t.runAsync(() async {
      for (var i = 0; i < 200 && !done(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await t.pumpAndSettle();
  }

  testWidgets('the + adds a bill, and invites someone on Members', (t) async {
    await show(t, GroupScreen(app: app, groupId: g.groupId));
    expect(find.byTooltip('Add bill'), findsOneWidget);
    await t.tap(find.text('Members'));
    await t.pumpAndSettle();
    expect(find.byTooltip('Add bill'), findsNothing);
    // Adding someone without the app stays in the list.
    expect(find.text('Add someone without the app'), findsOneWidget);
    await t.runAsync(() async {
      await t.tap(find.byTooltip('Invite someone'));
      for (var i = 0; i < 100; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await t.pump();
        if (find.text('Invite to Family').evaluate().isNotEmpty) break;
      }
    });
    await t.pumpAndSettle();
    expect(find.text('Invite to Family'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.text('Bills'));
    await t.pumpAndSettle();
    expect(find.byTooltip('Add bill'), findsOneWidget);
  });

  testWidgets('split unequally saves only once the amounts add up', (t) async {
    await show(t, AddExpenseScreen(app: app, groupId: g.groupId));
    await t.enterText(find.widgetWithText(TextField, 'Description'), 'Hotel');
    await t.enterText(find.widgetWithText(TextField, 'Amount'), '100');
    await t.tap(find.text('Split equally'));
    await t.pumpAndSettle();
    await t.tap(find.text('Split unequally').last);
    await t.pumpAndSettle();
    // It starts from an equal split, which adds up.
    expect(find.text('Adds up to the amount'), findsOneWidget);
    final fields = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.suffixText == 'EUR',
    );
    // The two members' fields, after the amount field.
    final parts = fields.evaluate().length;
    expect(parts, 3);
    await t.enterText(fields.at(1), '30');
    await t.pump();
    expect(find.text('20.00 EUR still to split'), findsOneWidget);
    expect(saveEnabled(t), isFalse);
    await t.enterText(fields.at(2), '80');
    await t.pump();
    expect(find.text('10.00 EUR too much'), findsOneWidget);
    expect(saveEnabled(t), isFalse);
    await t.enterText(fields.at(2), '70');
    await t.pump();
    expect(find.text('Adds up to the amount'), findsOneWidget);
    expect(saveEnabled(t), isTrue);
    await t.tap(save());
    await settle(t, () => g.state.expenses.isNotEmpty);
    final e = g.state.expenses.single;
    expect(e.splitKind, SplitKind.exact);
    expect(e.exactAmounts!.values.toSet(), {3000, 7000});

    // Editing it shows the same split again.
    await show(t, AddExpenseScreen(app: app, groupId: g.groupId, existing: e));
    expect(find.text('Split unequally'), findsOneWidget);
    expect(find.text('Adds up to the amount'), findsOneWidget);
    expect(saveEnabled(t), isTrue);
  });

  testWidgets('by shares shows what everyone pays', (t) async {
    await show(t, AddExpenseScreen(app: app, groupId: g.groupId));
    await t.enterText(find.widgetWithText(TextField, 'Description'), 'Taxi');
    await t.enterText(find.widgetWithText(TextField, 'Amount'), '30');
    await t.tap(find.text('Split equally'));
    await t.pumpAndSettle();
    await t.tap(find.text('By shares').last);
    await t.pumpAndSettle();
    expect(find.text('2 shares in all'), findsOneWidget);
    expect(find.text('15.00 EUR'), findsNWidgets(2));
    final shares = find.byWidgetPredicate(
      (w) => w is TextField && w.textAlign == TextAlign.end,
    );
    expect(shares, findsNWidgets(2));
    await t.enterText(shares.first, '2');
    await t.pump();
    expect(find.text('3 shares in all'), findsOneWidget);
    expect(find.text('20.00 EUR'), findsOneWidget);
    expect(find.text('10.00 EUR'), findsOneWidget);
    await t.enterText(shares.last, '0');
    await t.pump();
    expect(saveEnabled(t), isFalse);
    expect(
      find.text('Enter a share above 0 for everyone in the bill'),
      findsOneWidget,
    );
    await t.enterText(shares.last, '1');
    await t.pump();
    await t.tap(save());
    await settle(t, () => g.state.expenses.isNotEmpty);
    final e = g.state.expenses.single;
    expect(e.splitKind, SplitKind.shares);
    expect(e.weights!.values.toSet(), {2000, 1000});
    expect(e.weights!.keys.toSet(), {me, bob});
  });
}
