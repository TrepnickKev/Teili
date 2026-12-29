import 'dart:io';
import 'dart:ui' show Tristate;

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
import 'package:teili/ui/group_statistics.dart';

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

  testWidgets('every kind fits in German at 360 dp with large text', (t) async {
    t.view.physicalSize = const Size(360 * 3, 2400);
    t.view.devicePixelRatio = 3;
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: GroupTypePicker(
              groupId: 'abc',
              type: GroupType.crafts,
              color: null,
              onChanged: (_, _) {},
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    final chips = find.byType(ChoiceChip);
    expect(chips, findsNWidgets(GroupType.values.length));
    for (final name in [
      'Sport',
      'Gaming',
      'Basteln',
      'Heimwerken',
      'Sonstiges',
    ]) {
      expect(find.widgetWithText(ChoiceChip, name), findsOneWidget);
    }
    // Every chip is on the screen and none is cut, Sonstiges comes last.
    final rects = [
      for (final e in chips.evaluate()) t.getRect(find.byWidget(e.widget)),
    ];
    for (final r in rects) {
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(360));
    }
    final other = t.getRect(find.widgetWithText(ChoiceChip, 'Sonstiges'));
    expect(other, rects.last);
    final selected = t.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Basteln'),
    );
    expect(selected.selected, isTrue);
  });

  testWidgets('all 14 colours wrap at 360 dp with large text and are named', (
    t,
  ) async {
    t.view.physicalSize = const Size(360 * 3, 2400);
    t.view.devicePixelRatio = 3;
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final semantics = t.ensureSemantics();
    var picked = GroupColor.plum;
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (context, set) => GroupTypePicker(
                groupId: 'abc',
                type: GroupType.other,
                color: picked,
                onChanged: (_, c) => set(() => picked = c!),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    const names = [
      'Koralle', 'Orange', 'Gelb', 'Limette', 'Grün', 'Mint', 'Türkis', //
      'Himmelblau', 'Blau', 'Lila', 'Pflaume', 'Rosa', 'Schiefer', 'Sand',
    ];
    final rects = <Rect>[];
    for (final name in names) {
      final f = find.bySemanticsLabel(name);
      expect(f, findsOneWidget, reason: name);
      final r = t.getRect(f);
      expect(r.right, lessThanOrEqualTo(360), reason: name);
      rects.add(r);
    }
    // In the order of the picker, row by row.
    for (var i = 1; i < rects.length; i++) {
      final a = rects[i - 1], b = rects[i];
      expect(b.top > a.top || (b.top == a.top && b.left > a.left), isTrue);
    }
    // Only the picked one carries the tick and says it is selected.
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(
      t
          .getSemantics(find.bySemanticsLabel('Pflaume'))
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );
    await t.tap(find.bySemanticsLabel('Limette'));
    await t.pumpAndSettle();
    expect(picked, GroupColor.lime);
    expect(find.byIcon(Icons.check), findsOneWidget);
    semantics.dispose();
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

  group('statistics', () {
    Future<void> openStats(WidgetTester t, {String locale = 'en'}) async {
      await t.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: GroupScreen(app: app, groupId: g.groupId),
        ),
      );
      await t.pumpAndSettle();
      final tab = find.text(locale == 'en' ? 'Statistics' : 'Statistik');
      await t.ensureVisible(tab);
      await t.pumpAndSettle();
      await t.tap(tab);
      await t.pumpAndSettle();
    }

    testWidgets('an empty group says there is nothing to count yet', (t) async {
      await openStats(t);
      expect(find.textContaining('No bills yet'), findsOneWidget);
    });

    testWidgets('shows the total, categories and people with their labels', (
      t,
    ) async {
      final me = app.me.publicKeyHex;
      await t.runAsync(() async {
        final lea = await app.addManagedMember(g, 'Lea');
        await app.addExpense(
          g,
          title: 'Hotel',
          amount: 30000,
          payer: me,
          participants: [me, lea]..sort(),
          date: DateTime(2026, 12, 1),
          categoryId: await app.categoryFor(g, 'Hotel'),
        );
        await app.addExpense(
          g,
          title: 'Taxi',
          amount: 1000,
          payer: lea,
          participants: [me, lea]..sort(),
          date: DateTime(2026, 12, 3),
        );
      });
      final semantics = t.ensureSemantics();
      await openStats(t);
      final statsList = find
          .descendant(
            of: find.byType(GroupStatistics),
            matching: find.byType(Scrollable),
          )
          .first;
      expect(find.text('310.00 EUR'), findsWidgets);
      expect(find.text('Spending by day in EUR'), findsOneWidget);
      // The amount over each day with spending, none over the empty one.
      expect(find.text('300.00'), findsOneWidget);
      expect(find.text('10.00'), findsOneWidget);
      expect(find.text('0.00'), findsNothing);
      expect(find.text('Most expensive day'), findsOneWidget);
      // 310.00 over the 1st to the 3rd.
      expect(find.text('Average per day'), findsOneWidget);
      expect(find.text('103.33 EUR'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'^Average per day, 103\.33 EUR')),
        findsOneWidget,
      );
      expect(find.text('Dec 1'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'^December 1, 2026, 300\.00 EUR')),
        findsOneWidget,
      );
      await t.scrollUntilVisible(
        find.text('No category'),
        100,
        scrollable: statsList,
      );
      expect(find.text('Hotel'), findsOneWidget);
      // The bars are filled to their part, Hotel to 300 of 310.
      final hotelBar = find.descendant(
        of: find
            .ancestor(of: find.text('Hotel'), matching: find.byType(Semantics))
            .first,
        matching: find.byType(FractionallySizedBox),
      );
      final fill = t.getSize(hotelBar);
      expect(fill.height, 8);
      expect(fill.width, greaterThan(0));
      await t.scrollUntilVisible(find.text('Lea'), 100, scrollable: statsList);
      expect(find.text('Share 155.00 EUR'), findsNWidgets(2));
      expect(find.text('Paid 10.00 EUR'), findsOneWidget);
      expect(find.text('Paid 300.00 EUR'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('four tabs fit or scroll in German on a narrow phone', (
      t,
    ) async {
      t.view.physicalSize = const Size(360 * 3, 2400);
      t.view.devicePixelRatio = 3;
      t.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await openStats(t, locale: 'de');
      expect(t.takeException(), isNull);
      expect(find.textContaining('Noch keine Rechnungen'), findsOneWidget);
    });

    testWidgets('31 days of large amounts keep every label whole', (t) async {
      final me = app.me.publicKeyHex;
      await t.runAsync(() async {
        for (var d = 1; d <= 31; d++) {
          await app.addExpense(
            g,
            title: 'Day $d',
            amount: 1234567 + d,
            payer: me,
            participants: [me],
            date: DateTime(2026, 12, d),
          );
        }
      });
      t.view.physicalSize = const Size(360 * 3, 2400);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final semantics = t.ensureSemantics();
      await openStats(t);
      expect(t.takeException(), isNull);

      // Too many for the width, so without cents, and the chart scrolls,
      // opened at the latest day.
      expect(find.text('12346'), findsWidgets);
      expect(find.text('12345.98'), findsNothing);
      final chart = find.descendant(
        of: find.byType(GroupStatistics),
        matching: find.byWidgetPredicate(
          (w) =>
              w is SingleChildScrollView &&
              w.scrollDirection == Axis.horizontal,
        ),
      );
      expect(chart, findsOneWidget);
      expect(find.text('12/31'), findsOneWidget);
      // Screen readers still hear the exact amount.
      expect(
        find.bySemanticsLabel('December 31, 2026, 12345.98 EUR'),
        findsOneWidget,
      );
      // Every label is as wide as it needs, none is cut.
      for (final e in find.text('12346').evaluate()) {
        final text = e.renderObject! as dynamic;
        expect(text.didExceedMaxLines as bool, isFalse);
      }
      semantics.dispose();
    });

    testWidgets('small amounts keep their cents next to large ones', (t) async {
      final me = app.me.publicKeyHex;
      await t.runAsync(() async {
        for (var d = 1; d <= 31; d++) {
          await app.addExpense(
            g,
            title: 'Day $d',
            amount: d == 15 ? 40 : 123456,
            payer: me,
            participants: [me],
            date: DateTime(2026, 12, d),
          );
        }
      });
      t.view.physicalSize = const Size(360 * 3, 2400);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await openStats(t);
      expect(t.takeException(), isNull);
      expect(find.text('1235'), findsWidgets);
      expect(find.text('0.40'), findsOneWidget);
      expect(find.text('0'), findsNothing);
    });

    testWidgets('bills with unusual dates get a note, alone no chart', (
      t,
    ) async {
      final me = app.me.publicKeyHex;
      await t.runAsync(
        () => app.addExpense(
          g,
          title: 'Old',
          amount: 500,
          payer: me,
          participants: [me],
          date: DateTime(1970, 1, 1),
        ),
      );
      await openStats(t);
      expect(t.takeException(), isNull);
      expect(
        find.text(
          '1 bill is dated more than 10 years from today, so it is left out '
          'of the chart, the average and the most expensive day.',
        ),
        findsOneWidget,
      );
      expect(find.text('Spending by month in EUR'), findsNothing);
      expect(find.text('Spending by day in EUR'), findsNothing);
      expect(find.text('Most expensive day'), findsNothing);
      expect(find.text('Average per day'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(GroupStatistics),
          matching: find.text('Bills'),
        ),
        findsOneWidget,
      );
    });
  });
}
