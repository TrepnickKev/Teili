import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/l10n/app_localizations.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';
import 'package:teili/ui/add_expense_screen.dart';
import 'package:teili/ui/close_route.dart';
import 'package:teili/ui/group_screen.dart';

void main() {
  late Directory dir;
  late AppController app;
  late GroupReplica g;
  late String me;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('teili-close');
    app = AppController(
      identityStore: const IdentityStore(),
      groupStore: GroupStore(dir),
      settingsStore: SettingsStore(dir),
      backgroundSync: false,
    )..me = await Identity.generate();
    me = app.me.publicKeyHex;
    await app.setDisplayName('Emma');
    g = await app.createGroup('Family', 'EUR');
    await app.addExpense(
      g,
      title: 'Pizza',
      amount: 3000,
      payer: me,
      participants: [me],
      date: DateTime(2026, 12, 1),
    );
  });
  tearDown(() => dir.delete(recursive: true));

  testWidgets('a newcomer question never swallows Save', (t) async {
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: GroupScreen(app: app, groupId: g.groupId),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Add bill'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Description'), 'Hotel');
    await t.enterText(find.widgetWithText(TextField, 'Amount'), '100');

    // Mia's join syncs in while the bill is being added.
    await t.runAsync(() async {
      final mia = await Identity.generate();
      await g.append(mia, EventType.memberJoined, {
        'name': 'Mia',
        'invitedBy': me,
      });
      app.notifyListeners();
    });
    await t.pumpAndSettle();
    expect(find.text('Mia joined. Share earlier bills?'), findsNothing);

    await t.tap(find.text('Save'));
    // A second tap while saving saves nothing more.
    await t.tap(find.text('Save'), warnIfMissed: false);
    for (
      var i = 0;
      i < 200 && find.byType(AddExpenseScreen).evaluate().isNotEmpty;
      i++
    ) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(find.byType(AddExpenseScreen), findsNothing);
    expect(g.state.expenses.where((e) => e.title == 'Hotel'), hasLength(1));
    // Back on the group, the question comes up.
    expect(find.text('Mia joined. Share earlier bills?'), findsOneWidget);
  });

  testWidgets('a waiting dialog closes only itself', (t) async {
    late BuildContext ctx;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            ctx = c;
            return const Scaffold();
          },
        ),
      ),
    );
    final close = showWaitingDialog(ctx, 'Asking for an invoice');
    await t.pump();
    showDialog<void>(
      context: ctx,
      builder: (_) => const AlertDialog(content: Text('On top')),
    ).ignore();
    await t.pump();
    close();
    await t.pumpAndSettle();
    expect(find.text('Asking for an invoice'), findsNothing);
    expect(find.text('On top'), findsOneWidget);
  });
}
