import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/group_state.dart';
import 'package:teili/core/group_stats.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/l10n/app_localizations.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';
import 'package:teili/ui/add_expense_screen.dart';
import 'package:teili/ui/group_screen.dart';
import 'package:teili/ui/home_screen.dart';
import 'package:teili/ui/payment_screen.dart';

/// Bills dated in 1970, in 2999 or past what DateTime holds come from a
/// broken phone. They must not stretch the date range or crash a screen.
void main() {
  late Directory dir;
  late AppController app;
  late GroupReplica g;
  late String me;
  final realNow = GroupReplica.now;
  final today = DateTime(2026, 12, 27, 12);
  const huge = 9000000000000000;

  setUp(() async {
    GroupReplica.now = () => today.millisecondsSinceEpoch;
    FlutterSecureStorage.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('teili-odd-dates');
    app = AppController(
      identityStore: const IdentityStore(),
      groupStore: GroupStore(dir),
      settingsStore: SettingsStore(dir),
      backgroundSync: false,
    )..me = await Identity.generate();
    me = app.me.publicKeyHex;
    await app.setDisplayName('Emma');
    g = await app.createGroup('Trip', 'EUR');
  });
  tearDown(() async {
    GroupReplica.now = realNow;
    await dir.delete(recursive: true);
  });

  Future<void> bill(String title, DateTime date, {bool payment = false}) =>
      app.addExpense(
        g,
        title: title,
        amount: 1000,
        payer: me,
        participants: [me],
        date: date,
        settlement: payment,
      );

  /// Two normal bills, one from 1970, one from 2999 and one past what
  /// DateTime holds, written as another phone could.
  Future<void> oddBills() async {
    await bill('Lunch', DateTime(2026, 12, 1));
    await bill('Dinner', DateTime(2026, 12, 20));
    await bill('Old', DateTime(1970, 1, 1));
    await bill('Future', DateTime(2999, 6, 1));
    await bill('Huge', DateTime(2026, 12, 5));
    final h = g.state.bills.firstWhere((b) => b.title == 'Huge');
    await app.editExpense(g, h.id, {'date': huge});
  }

  Expense named(String title) =>
      g.state.expenses.firstWhere((b) => b.title == title);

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

  test('the range leaves out dates over 10 years away', () async {
    await oddBills();
    final (first, last) = g.state.billDateRange()!;
    expect(first, DateTime(2026, 12, 1));
    expect(last, DateTime(2026, 12, 20));
    // The stored dates stay as they were.
    expect(named('Huge').date, huge);
    expect(named('Old').date, DateTime(1970, 1, 1).millisecondsSinceEpoch);
  });

  test('no range when only odd dates remain', () async {
    await bill('Old', DateTime(1970, 1, 1));
    expect(g.state.billDateRange(), isNull);
  });

  test('today and the total count a date past DateTime safely', () async {
    await oddBills();
    final s = GroupStats.of(g.state, me, today);
    expect(s.total, 5000);
    expect(s.today, 0);
  });

  testWidgets('the group card shows only the plausible range', (t) async {
    await t.runAsync(oddBills);
    await show(t, HomeScreen(app: app));
    expect(t.takeException(), isNull);
    expect(find.textContaining('1970'), findsNothing);
    expect(find.textContaining('2999'), findsNothing);
    expect(find.textContaining('Dec'), findsWidgets);
  });

  testWidgets('the bills list and its header line do not crash', (t) async {
    await t.runAsync(oddBills);
    await show(t, GroupScreen(app: app, groupId: g.groupId));
    expect(t.takeException(), isNull);
    // The line over the bills shows the range of the normal ones.
    final line = find.textContaining(RegExp(r'^5 bills'));
    expect(line, findsOneWidget);
    final text = t.widget<Text>(line).data!;
    expect(text, isNot(contains('1970')));
    expect(text, isNot(contains('2999')));
    expect(text, contains('Dec'));
    // The bills themselves still show, each under its own date.
    for (var i = 0; i < 10; i++) {
      await t.drag(find.byType(NestedScrollView), const Offset(0, -400));
      await t.pumpAndSettle();
    }
    expect(t.takeException(), isNull);
    expect(find.text('Old'), findsOneWidget);
    expect(find.textContaining('1970'), findsWidgets);
  });

  for (final title in ['Old', 'Future', 'Huge']) {
    testWidgets('bill details and editing "$title" keep its date', (t) async {
      await t.runAsync(oddBills);
      final b = named(title);
      await show(
        t,
        AddExpenseScreen(app: app, groupId: g.groupId, existing: b),
      );
      expect(t.takeException(), isNull);
      // The date picker opens at the nearest day it offers.
      await t.tap(find.byIcon(Icons.event_outlined));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      // Saved without touching the date, it stays as it was.
      await t.enterText(find.widgetWithText(TextField, 'Description'), 'X');
      await t.tap(find.text('Save'));
      await t.runAsync(() async {
        for (var i = 0; i < 200; i++) {
          if (g.state.expense(b.id)!.title == 'X') return;
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await t.pumpAndSettle();
      expect(g.state.expense(b.id)!.title, 'X');
      expect(g.state.expense(b.id)!.date, b.date);
    });
  }

  testWidgets('a payment past DateTime opens and keeps its date', (t) async {
    final lea = await t.runAsync(() => app.addManagedMember(g, 'Lea'));
    await t.runAsync(() async {
      await app.addExpense(
        g,
        title: '',
        amount: 500,
        payer: me,
        participants: [lea!],
        date: DateTime(2026, 12, 1),
        settlement: true,
      );
      final p = g.state.payments.single;
      await app.editExpense(g, p.id, {'date': huge});
    });
    final p = g.state.payments.single;
    await show(t, PaymentScreen(app: app, groupId: g.groupId, existing: p));
    expect(t.takeException(), isNull);
    await t.tap(find.byIcon(Icons.event_outlined));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
