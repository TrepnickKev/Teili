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
import 'package:teili/ui/categories_screen.dart';
import 'package:teili/ui/group_screen.dart';

void main() {
  late Directory dir;
  late AppController app;
  late GroupReplica g;
  late String me;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('teili-category');
    app = AppController(
      identityStore: const IdentityStore(),
      groupStore: GroupStore(dir),
      settingsStore: SettingsStore(dir),
      backgroundSync: false,
    )..me = await Identity.generate();
    me = app.me.publicKeyHex;
    await app.setDisplayName('Emma');
    g = await app.createGroup('Family', 'EUR');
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

  /// A bill "Pizza" in category "Food", and the category's id.
  Future<String> pizza(WidgetTester t) async {
    late String id;
    await t.runAsync(() async {
      id = (await app.categoryFor(g, 'Food'))!;
      await app.addExpense(
        g,
        title: 'Pizza',
        amount: 3000,
        payer: me,
        participants: [me],
        date: DateTime(2026, 12, 1),
        categoryId: id,
      );
    });
    return id;
  }

  testWidgets('a new name is offered as a category to add', (t) async {
    await show(t, AddExpenseScreen(app: app, groupId: g.groupId));
    await t.enterText(
      find.widgetWithText(TextField, 'Category (optional)'),
      'Fun',
    );
    await t.pumpAndSettle();
    expect(find.text('Add category “Fun”'), findsOneWidget);
  });

  testWidgets('a used category is suggested, an unused one is not', (t) async {
    await pizza(t);
    await t.runAsync(() => app.categoryFor(g, 'Fun'));
    await show(t, AddExpenseScreen(app: app, groupId: g.groupId));
    await t.enterText(
      find.widgetWithText(TextField, 'Category (optional)'),
      'f',
    );
    await t.pumpAndSettle();
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Fun'), findsNothing);
    // The list of all categories still has it.
    await show(t, CategoriesScreen(app: app, groupId: g.groupId));
    expect(find.text('Fun'), findsOneWidget);
    expect(find.text('No bills'), findsNothing);
  });

  testWidgets('an edit keeps the category renamed meanwhile', (t) async {
    final food = await pizza(t);
    final bill = g.state.bills.single;
    await show(
      t,
      AddExpenseScreen(app: app, groupId: g.groupId, existing: bill),
    );
    await t.runAsync(() => app.renameCategory(g, food, 'Groceries'));
    await t.enterText(find.widgetWithText(TextField, 'Description'), 'Pasta');
    await t.tap(find.text('Save'));
    // Wait for the save itself, however long the disk takes.
    await t.runAsync(() async {
      for (var i = 0; i < 200; i++) {
        if (g.state.expense(bill.id)!.title == 'Pasta') return;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await t.pumpAndSettle();
    final s = g.state;
    expect(s.expense(bill.id)!.title, 'Pasta');
    expect(s.categoryOf(s.expense(bill.id)!)!.name, 'Groceries');
    expect(s.categories.map((c) => c.name), ['Groceries']);
    expect(
      g.events.where((e) => e.type == EventType.categoryCreated),
      hasLength(1),
    );
  });

  testWidgets('a search without a match says so', (t) async {
    await pizza(t);
    await show(t, GroupScreen(app: app, groupId: g.groupId));
    await t.tap(find.byTooltip('Search bills'));
    await t.pumpAndSettle();
    expect(find.widgetWithText(ChoiceChip, 'Food'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'zzz');
    await t.pumpAndSettle();
    expect(find.text('No bill matches your search.'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'pizza');
    await t.pumpAndSettle();
    expect(find.text('No bill matches your search.'), findsNothing);
  });
}
