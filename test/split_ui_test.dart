import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/core/receipt_parser.dart';
import 'package:teili/core/split.dart';
import 'package:teili/l10n/app_localizations.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';
import 'package:teili/ui/add_expense_screen.dart';
import 'package:teili/ui/avatar.dart';
import 'package:teili/ui/format.dart';
import 'package:teili/ui/group_look.dart';
import 'package:teili/ui/group_screen.dart';
import 'package:teili/ui/home_screen.dart';
import 'package:teili/ui/receipt_scan.dart';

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
      backgroundSync: false,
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
    expect(find.text('Total 2'), findsOneWidget);
    expect(find.text('15.00 EUR'), findsNWidgets(2));
    final shares = find.byWidgetPredicate(
      (w) => w is TextField && w.textAlign == TextAlign.end,
    );
    expect(shares, findsNWidgets(2));
    await t.enterText(shares.first, '2');
    await t.pump();
    expect(find.text('Total 3'), findsOneWidget);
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

  testWidgets('parts follow the amount and survive ticking someone', (t) async {
    // Tall enough to show everyone and the hint below them.
    t.view.physicalSize = const Size(1080, 3200);
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      final c = await Identity.generate();
      await g.append(c, EventType.memberJoined, {
        'name': 'Carl',
        'invitedBy': me,
      });
    });
    await show(t, AddExpenseScreen(app: app, groupId: g.groupId));
    await t.tap(find.text('Split equally'));
    await t.pumpAndSettle();
    await t.tap(find.text('Split unequally').last);
    await t.pumpAndSettle();
    final amount = find.widgetWithText(TextField, 'Amount');
    final parts = find.byWidgetPredicate(
      (w) => w is TextField && w.textAlign == TextAlign.end,
    );
    String text(int i) => t.widget<TextField>(parts.at(i)).controller!.text;
    // Typed digit by digit, the parts keep following the amount.
    for (final typed in ['9', '90', '90.0']) {
      await t.enterText(amount, typed);
      await t.pump();
    }
    expect([text(0), text(1), text(2)], ['30.00', '30.00', '30.00']);
    expect(find.text('Adds up to the amount'), findsOneWidget);

    // Once typed in by hand, ticking someone keeps everyone else's parts.
    await t.enterText(parts.at(0), '50');
    await t.enterText(parts.at(1), '25');
    await t.pump();
    await t.tap(find.widgetWithText(CheckboxListTile, 'Carl'));
    await t.pump();
    expect(parts, findsNWidgets(2));
    expect([text(0), text(1)], ['50', '25']);
    await t.tap(find.widgetWithText(CheckboxListTile, 'Carl'));
    await t.pump();
    expect([text(0), text(1), text(2)], ['50', '25', '']);
    expect(
      find.text('Enter an amount above 0 for everyone in the bill'),
      findsOne,
    );

    // Shares too, and the newcomer starts with one.
    await t.tap(find.text('Split unequally'));
    await t.pumpAndSettle();
    await t.tap(find.text('By shares').last);
    await t.pumpAndSettle();
    await t.enterText(parts.at(0), '2');
    await t.pump();
    await t.tap(find.widgetWithText(CheckboxListTile, 'Carl'));
    await t.pump();
    await t.tap(find.widgetWithText(CheckboxListTile, 'Carl'));
    await t.pump();
    expect([text(0), text(1), text(2)], ['2', '1', '1']);
    expect(find.text('Total 4'), findsOneWidget);
  });

  group('group cards', () {
    testWidgets('a group picture fills its card in place of the icon', (
      t,
    ) async {
      // A 1 by 1 PNG.
      final png = Uint8List.fromList([
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        0x00,
        0x00,
        0x00,
        0x0D,
        0x49,
        0x48,
        0x44,
        0x52,
        0x00,
        0x00,
        0x00,
        0x01,
        0x00,
        0x00,
        0x00,
        0x01,
        0x08,
        0x06,
        0x00,
        0x00,
        0x00,
        0x1F,
        0x15,
        0xC4,
        0x89,
        0x00,
        0x00,
        0x00,
        0x0D,
        0x49,
        0x44,
        0x41,
        0x54,
        0x78,
        0x9C,
        0x63,
        0xF8,
        0xCF,
        0xC0,
        0xF0,
        0x1F,
        0x00,
        0x05,
        0x00,
        0x01,
        0xFF,
        0x89,
        0x99,
        0x3D,
        0x1D,
        0x00,
        0x00,
        0x00,
        0x00,
        0x49,
        0x45,
        0x4E,
        0x44,
        0xAE,
        0x42,
        0x60,
        0x82,
      ]);
      await t.runAsync(() => app.setPicture(g.groupId, png));
      expect(app.pictureOf(g.groupId), isNotNull);
      await show(t, HomeScreen(app: app));
      expect(find.text('Family'), findsOneWidget);
      final card = find.ancestor(
        of: find.text('Family'),
        matching: find.byType(Card),
      );
      expect(
        find.descendant(of: card, matching: find.byType(Image)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.byType(GroupMark)),
        findsNothing,
      );
      await show(t, GroupScreen(app: app, groupId: g.groupId));
      expect(find.byType(Image), findsWidgets);
    });

    testWidgets('dates over two months or years stay whole on a narrow phone', (
      t,
    ) async {
      // With the real font, as the test font is far wider than Roboto.
      final cache = Platform.resolvedExecutable.split(
        RegExp(r'[\\/]bin[\\/]cache[\\/]'),
      );
      final font = File(
        '${cache.first}/bin/cache/artifacts/material_fonts/roboto-regular.ttf',
      );
      if (cache.length < 2 || !font.existsSync()) {
        markTestSkipped('Roboto not found next to the Flutter SDK');
        return;
      }
      await t.runAsync(() async {
        final loader = FontLoader('Roboto')
          ..addFont(font.readAsBytes().then(ByteData.sublistView));
        await loader.load();
        for (var i = 0; i < 10; i++) {
          final other = await Identity.generate();
          await g.append(other, EventType.memberJoined, {
            'name': 'M$i',
            'invitedBy': me,
          });
        }
        for (var i = 0; i < 34; i++) {
          await app.addExpense(
            g,
            title: 'Bill $i',
            amount: 1000,
            payer: me,
            participants: [me],
            date: i == 0 ? DateTime(2026, 12, 28) : DateTime(2027, 1, 3),
          );
        }
      });
      t.view.physicalSize = const Size(360 * 3, 2400);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      for (final (locale, dates) in [
        ('en', '28 Dec 2026 – 3 Jan 2027'),
        ('de', '28. Dez. 2026 – 3. Jan. 2027'),
      ]) {
        await t.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            locale: Locale(locale),
            theme: ThemeData(fontFamily: 'Roboto'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: HomeScreen(app: app),
          ),
        );
        await t.pumpAndSettle();
        final shown = find.text(dates);
        expect(shown, findsOneWidget, reason: locale);
        final cut =
            (t.renderObject(shown) as dynamic).didExceedMaxLines as bool;
        expect(cut, isFalse, reason: locale);
      }
    });

    Future<void> owe(WidgetTester t, GroupReplica group, int amount) =>
        t.runAsync(
          () => app.addExpense(
            group,
            title: 'Hotel',
            amount: amount * 2,
            payer: bob,
            participants: [me, bob]..sort(),
            date: DateTime(2026, 12, 1),
          ),
        );

    List<double> heights(WidgetTester t) => [
      for (final e in find.byType(Card).evaluate())
        t.getSize(find.byWidget(e.widget)).height,
    ];

    testWidgets(
      'every card has the same height and the badge sits under the name',
      (t) async {
        await owe(t, g, 1234567);
        late GroupReplica settled, long;
        await t.runAsync(() async {
          settled = await app.createGroup('Done', 'EUR');
          await app.addExpense(
            settled,
            title: 'Snack',
            amount: 500,
            payer: me,
            participants: [me],
            date: DateTime(2026, 12, 1),
          );
          long = await app.createGroup(
            'A group with a very long name that cannot fit on one line at all',
            'EUR',
          );
        });
        await show(t, HomeScreen(app: app));
        expect(heights(t).toSet(), hasLength(1));
        expect(find.text('Settled up'), findsOneWidget);
        expect(find.text('You owe'), findsOneWidget);
        expect(find.text('12345.67 EUR'), findsOneWidget);
        expect(t.takeException(), isNull);
        // The badge is one line under the name, at the start, and leaves the
        // end of the card to the large icon.
        final name = t.getRect(find.text('Family'));
        final badge = t.getRect(find.text('You owe'));
        final amount = t.getRect(find.text('12345.67 EUR'));
        expect(badge.top, greaterThan(name.bottom));
        expect(badge.left, closeTo(name.left, 12));
        expect(amount.top, closeTo(badge.top, 2));
        final card = t.getRect(
          find.ancestor(of: find.text('Family'), matching: find.byType(Card)),
        );
        expect(amount.right, lessThanOrEqualTo(card.right - 80));
        // Screen readers hear the label with the figure.
        final semantics = t.ensureSemantics();
        await t.pump();
        expect(
          find.bySemanticsLabel(RegExp(r'You owe, 12345\.67 EUR')),
          findsOneWidget,
        );
        semantics.dispose();
        expect(settled.state.name, 'Done');
        expect(long.state.name, startsWith('A group'));
      },
    );

    testWidgets('with large text the cards grow alike and nothing overflows', (
      t,
    ) async {
      await owe(t, g, 1234567);
      await t.runAsync(() => app.createGroup('Done', 'EUR'));
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 3;
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await show(t, HomeScreen(app: app));
      expect(t.takeException(), isNull);
      final hs = heights(t);
      expect(hs.toSet(), hasLength(1));
      t.platformDispatcher.textScaleFactorTestValue = 1;
      await t.pumpAndSettle();
      expect(heights(t).first, lessThan(hs.first));
    });
  });

  testWidgets('every way to split shows the avatars on the left', (t) async {
    await show(t, AddExpenseScreen(app: app, groupId: g.groupId));
    await t.enterText(find.widgetWithText(TextField, 'Amount'), '30');
    var current = 'Split equally';
    for (final kind in [
      'Split equally',
      'Split unequally',
      'By shares',
      'By percentage',
    ]) {
      if (kind != current) {
        await t.tap(find.text(current));
        await t.pumpAndSettle();
        await t.tap(find.text(kind).last);
        await t.pumpAndSettle();
        current = kind;
      }
      for (final name in ['Emma', 'Bob']) {
        final row = find.widgetWithText(CheckboxListTile, name);
        final avatar = find.descendant(
          of: row,
          matching: find.byType(MemberAvatar),
        );
        expect(avatar, findsOneWidget, reason: '$kind, $name');
        // Left of the name.
        expect(
          t.getTopLeft(avatar).dx,
          lessThan(
            t
                .getTopLeft(find.descendant(of: row, matching: find.text(name)))
                .dx,
          ),
          reason: '$kind, $name',
        );
      }
    }
  });

  testWidgets('a scanned receipt fills in and marks the fields', (t) async {
    final now = DateTime.now();
    final receiptDay = DateTime(now.year, now.month, now.day - 10);
    await show(
      t,
      AddExpenseScreen(
        app: app,
        groupId: g.groupId,
        scan: (_) async => ReceiptGuess(
          amount: 716,
          title: 'REWE Markt GmbH',
          date: receiptDay,
        ),
      ),
    );
    await t.tap(find.byTooltip('Scan receipt'));
    await t.pumpAndSettle();
    expect(find.text('7.16'), findsOneWidget);
    expect(find.text('REWE Markt GmbH'), findsOneWidget);
    expect(
      find.text(
        formatDay(receiptDay, lookupAppLocalizations(const Locale('en'))),
      ),
      findsOneWidget,
    );
    expect(find.text('From the receipt, please check'), findsNWidgets(3));
    expect(
      find.text('Filled in from the receipt. Please check before saving.'),
      findsOneWidget,
    );
    // Nothing is saved on its own.
    expect(g.state.expenses, isEmpty);
    // Changing the amount takes its mark away.
    await t.enterText(find.widgetWithText(TextField, 'Amount'), '7.50');
    await t.pump();
    expect(find.text('From the receipt, please check'), findsNWidgets(2));
  });

  testWidgets('a receipt without a total says so', (t) async {
    await show(
      t,
      AddExpenseScreen(
        app: app,
        groupId: g.groupId,
        scan: (_) async => const ReceiptGuess(),
      ),
    );
    await t.tap(find.byTooltip('Scan receipt'));
    await t.pumpAndSettle();
    expect(
      find.textContaining('No total found on this receipt.'),
      findsOneWidget,
    );
    expect(find.text('From the receipt, please check'), findsNothing);
  });

  testWidgets('a camera that cannot be used says so', (t) async {
    await show(
      t,
      AddExpenseScreen(
        app: app,
        groupId: g.groupId,
        scan: (_) async =>
            throw const ReceiptScanError(ReceiptScanProblem.noCamera),
      ),
    );
    await t.tap(find.byTooltip('Scan receipt'));
    await t.pumpAndSettle();
    expect(
      find.text(
        "Teili can't use the camera. You can allow it in the Android settings.",
      ),
      findsOneWidget,
    );
    expect(find.textContaining('No total found'), findsNothing);
  });

  testWidgets('a PDF with a password says so', (t) async {
    await show(
      t,
      AddExpenseScreen(
        app: app,
        groupId: g.groupId,
        scan: (_) async =>
            throw const ReceiptScanError(ReceiptScanProblem.pdfLocked),
      ),
    );
    await t.tap(find.byTooltip('Scan receipt'));
    await t.pumpAndSettle();
    expect(
      find.text(
        "This PDF is protected with a password, so Teili can't read it.",
      ),
      findsOneWidget,
    );
  });
}
