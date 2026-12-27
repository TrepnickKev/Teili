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
import 'package:teili/ui/activity_text.dart';
import 'package:teili/ui/payment_screen.dart';

void main() {
  late Directory dir;
  late AppController app;
  late Identity bob;
  late GroupReplica g;
  late String me;

  Future<void> setUpGroup() async {
    FlutterSecureStorage.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('teili-pay');
    app = AppController(
      identityStore: const IdentityStore(),
      groupStore: GroupStore(dir),
      settingsStore: SettingsStore(dir),
      backgroundSync: false,
    )..me = await Identity.generate();
    await app.setDisplayName('Me');
    me = app.me.publicKeyHex;
    bob = await Identity.generate();
    g = await app.createGroup('Lisbon', 'EUR');
    await g.append(bob, EventType.memberJoined, {
      'name': 'Bob',
      'invitedBy': me,
    }, minLamport: g.maxLamport + 1);
  }

  Future<void> addDinner() => app.addExpense(
    g,
    title: 'Dinner',
    amount: 8100,
    payer: bob.publicKeyHex,
    participants: [me, bob.publicKeyHex]..sort(),
    date: DateTime(2026, 12, 11),
  );

  /// Saving the group runs on after the screen closes. Waits until the
  /// file on disk has every entry and no write is half done, so the
  /// tear-down never deletes the folder under a running save.
  Future<void> savedToDisk(WidgetTester t) => t.runAsync(() async {
    final tmp = File('${dir.path}/groups/${g.groupId}.json.tmp');
    for (var i = 0; i < 100; i++) {
      final stored = await GroupStore(dir).loadAll();
      if (stored.length == 1 &&
          stored.single.maxLamport == g.maxLamport &&
          !await tmp.exists()) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    fail('the group was not saved within 5 seconds');
  });

  Future<void> pump(WidgetTester t, Widget screen, {String locale = 'en'}) =>
      t.pumpWidget(
        MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: screen,
        ),
      );

  test('a group is settled up once all balances are zero', () async {
    await setUpGroup();
    addTearDown(() => dir.delete(recursive: true));
    expect(g.state.settledUp, isFalse); // no bills yet
    await addDinner();
    expect(g.state.settledUp, isFalse);
    await app.recordSettlement(g, g.state.suggestedTransfers.single);
    expect(g.state.settledUp, isTrue);
    // Payments are not bills: one bill, one payment.
    expect(g.state.bills.length, 1);
    expect(g.state.payments.length, 1);
    await addDinner();
    expect(g.state.settledUp, isFalse); // a new bill opens it again
  });

  testWidgets('Pay prefills the open amount and a partial payment leaves '
      'the rest open', (t) async {
    await t.runAsync(setUpGroup);
    addTearDown(() => dir.delete(recursive: true));
    await t.runAsync(addDinner);
    final open = g.state.suggestedTransfers.single;
    expect(open, Transfer(me, bob.publicKeyHex, 4050));

    await pump(t, PaymentScreen(app: app, groupId: g.groupId, transfer: open));
    expect(find.text('Record payment'), findsOneWidget);
    expect(find.text('Add bill'), findsNothing);
    expect(find.widgetWithText(TextField, '40.50'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Me paid Bob'), findsOneWidget);

    await t.enterText(find.widgetWithText(TextField, '40.50'), '20');
    await t.pump();
    expect(find.text('20.50 EUR stays open'), findsOneWidget);
    await t.runAsync(() async {
      await t.tap(find.text('Save'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await t.pumpAndSettle();

    final paid = g.state.expenses.firstWhere((e) => e.settlement);
    expect(paid.amount, 2000);
    expect(paid.payer, me);
    expect(paid.participants, [bob.publicKeyHex]);
    // Left as suggested, so every phone says it in its own language.
    expect(paid.title, '');
    expect(
      g.state.suggestedTransfers.single,
      Transfer(me, bob.publicKeyHex, 2050),
    );
    await savedToDisk(t);
  });

  testWidgets('editing a payment keeps it a payment', (t) async {
    await t.runAsync(setUpGroup);
    addTearDown(() => dir.delete(recursive: true));
    await t.runAsync(addDinner);
    await t.runAsync(
      () => app.recordSettlement(g, g.state.suggestedTransfers.single),
    );
    final paid = g.state.expenses.firstWhere((e) => e.settlement);

    await pump(
      t,
      PaymentScreen(app: app, groupId: g.groupId, existing: paid),
      locale: 'de',
    );
    expect(find.text('Zahlung bearbeiten'), findsOneWidget);
    expect(
      find.widgetWithText(TextField, 'Mit Lightning ausgeglichen'),
      findsOneWidget,
    );
    await t.enterText(find.widgetWithText(TextField, '40,50'), '40');
    await t.runAsync(() async {
      await t.tap(find.text('Speichern'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await t.pumpAndSettle();

    final edited = g.state.expenses.firstWhere((e) => e.id == paid.id);
    expect(edited.settlement, isTrue);
    expect(edited.amount, 4000);
    await savedToDisk(t);
    // The untouched description stays the stored Lightning one.
    expect(edited.title, settledWithLightningTitle);
  });

  test('payments are labelled in each language', () async {
    await setUpGroup();
    addTearDown(() => dir.delete(recursive: true));
    await addDinner();
    await app.addExpense(
      g,
      title: '',
      amount: 4050,
      payer: me,
      participants: [bob.publicKeyHex],
      date: DateTime(2026, 12, 11),
      settlement: true,
    );
    final paid = g.state.expenses.firstWhere((e) => e.settlement);
    final en = lookupAppLocalizations(const Locale('en'));
    final de = lookupAppLocalizations(const Locale('de'));
    expect(en.billSettledUp, 'Settled up');
    expect(de.billSettledUp, 'Quitt');
    expect(expenseTitle(paid, g.state, en), 'Me paid Bob');
    expect(expenseTitle(paid, g.state, de), 'Me hat Bob bezahlt');
    expect(de.billSettlementPair('Me', 'Bob'), 'Me → Bob');
    expect(
      de.billSettlementLine('Me', 'Bob', de.billSettledWithLightning),
      'Me → Bob · Mit Lightning ausgeglichen',
    );
  });

  test('the date range comes from bills only', () async {
    await setUpGroup();
    addTearDown(() => dir.delete(recursive: true));
    await addDinner(); // 11 Dec 2026
    await app.addExpense(
      g,
      title: '',
      amount: 4050,
      payer: me,
      participants: [bob.publicKeyHex],
      date: DateTime(2026, 12, 20),
      settlement: true,
    );
    final range = g.state.billDateRange()!;
    expect(range.$1, DateTime(2026, 12, 11));
    expect(range.$2, DateTime(2026, 12, 11));
    final de = lookupAppLocalizations(const Locale('de'));
    expect(de.billCount(1), '1 Rechnung');
    expect(de.paymentCount(2), '2 Zahlungen');
  });
}
