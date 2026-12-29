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
import 'package:teili/ui/home_screen.dart';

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
    g = await app.createGroup('Trip', 'EUR', icon: 'flight');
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

  Color? autoSwatch(WidgetTester t) {
    final box = t.widget<Container>(
      find.descendant(
        of: find.byTooltip('Automatic colour'),
        matching: find.byType(Container),
      ),
    );
    return (box.decoration! as BoxDecoration).color;
  }

  Future<void> narrowAndLarge(WidgetTester t) async {
    t.view.physicalSize = const Size(360 * 3, 2400);
    t.view.devicePixelRatio = 3;
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  }

  Future<void> showIn(WidgetTester t, String locale, Widget home) async {
    await t.pumpWidget(
      MaterialApp(
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('the automatic colour shows none before the group has an id', (
    t,
  ) async {
    Widget picker(String id) => Scaffold(
      body: SingleChildScrollView(
        child: GroupLookPicker(
          groupId: id,
          name: 'Trip',
          icon: null,
          color: null,
          onChanged: (_, _) {},
        ),
      ),
    );
    await show(t, picker(''));
    final theme = Theme.of(t.element(find.byType(GroupLookPicker)));
    expect(autoSwatch(t), theme.colorScheme.surfaceContainerHighest);
    await show(t, picker('abc'));
    expect(
      autoSwatch(t),
      GroupTint.of(
        GroupColor.fromId('abc'),
        theme.brightness,
        theme.colorScheme.surface,
      ).tint,
    );
  });

  testWidgets('all 14 colours wrap at 360 dp with large text and are named', (
    t,
  ) async {
    await narrowAndLarge(t);
    final semantics = t.ensureSemantics();
    var picked = GroupColor.plum;
    await showIn(
      t,
      'de',
      Scaffold(
        body: SingleChildScrollView(
          child: StatefulBuilder(
            builder: (context, set) => GroupLookPicker(
              groupId: 'abc',
              name: 'Urlaub',
              icon: null,
              color: picked,
              onChanged: (_, c) => set(() => picked = c!),
            ),
          ),
        ),
      ),
    );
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

  testWidgets('New group shows the automatic icon while the name is typed', (
    t,
  ) async {
    await show(t, HomeScreen(app: app));
    await t.tap(find.text('New group'));
    await t.pumpAndSettle();
    expect(find.text('Kind of group'), findsNothing);
    expect(find.text('Fits the group name, now Other'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Skiing 2027');
    await t.pump();
    expect(find.text('Fits the group name, now Skiing'), findsOneWidget);
    expect(find.byIcon(Icons.downhill_skiing), findsOneWidget);
    // A chosen icon stays when the name changes.
    await t.tap(find.text('Automatic'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, 'hund');
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Pets'));
    await t.pumpAndSettle();
    expect(find.text('Pets'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Pizza');
    await t.pump();
    expect(find.text('Pets'), findsOneWidget);
    await t.tap(find.text('Create'));
    await t.pumpAndSettle();
    final made = app.groups.firstWhere((g) => g.state.name == 'Pizza');
    expect(made.state.pickedIcon, 'pets');
    expect(made.state.pickedColor, isNull);
  });

  group('icon picker', () {
    Future<IconChoice?> open(
      WidgetTester t, {
      String locale = 'en',
      String? selected,
    }) async {
      IconChoice? result;
      var done = false;
      await showIn(
        t,
        locale,
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  result = await Navigator.of(context).push<IconChoice>(
                    MaterialPageRoute(
                      builder: (_) => IconPickerScreen(
                        name: 'Geburtstag Anna',
                        selected: selected,
                        color: GroupColor.plum,
                      ),
                    ),
                  );
                  done = true;
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      return done ? result : null;
    }

    testWidgets('fits at 360 dp with large text, in sections', (t) async {
      await narrowAndLarge(t);
      await open(t, locale: 'de');
      expect(t.takeException(), isNull);
      expect(find.text('Automatisch'), findsOneWidget);
      expect(find.text('Passt zum Gruppennamen, gerade Geburtstag'), findsOne);
      expect(find.text('Reisen und Orte'), findsOneWidget);
      // Further down, every section in turn.
      final list = find.byType(CustomScrollView);
      await t.scrollUntilVisible(
        find.text('Weitere'),
        400,
        scrollable: find.descendant(
          of: list,
          matching: find.byType(Scrollable),
        ),
      );
      expect(t.takeException(), isNull);
    });

    testWidgets('searches in both languages whatever the app language', (
      t,
    ) async {
      final semantics = t.ensureSemantics();
      await open(t);
      final field = find.byType(TextField);
      for (final (query, label) in [
        ('hund', 'Pets'),
        ('Gepäck', 'Holiday'),
        ('gepaeck', 'Holiday'),
        ('PIZZA', 'Pizza'),
        ('fahrr', 'Cycling'),
      ]) {
        await t.enterText(field, query);
        await t.pumpAndSettle();
        expect(find.bySemanticsLabel(label), findsWidgets, reason: query);
        expect(find.text('Automatic'), findsNothing);
      }
      await t.enterText(field, 'xyzzy');
      await t.pumpAndSettle();
      expect(
        find.text(
          'No icon found for "xyzzy". Try another word in English or German.',
        ),
        findsOneWidget,
      );
      await t.tap(find.byTooltip('Clear search'));
      await t.pumpAndSettle();
      expect(find.text('Automatic'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('marks the chosen icon and returns the one tapped', (t) async {
      final semantics = t.ensureSemantics();
      IconChoice? got;
      await showIn(
        t,
        'en',
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async =>
                  got = await Navigator.of(context).push<IconChoice>(
                    MaterialPageRoute(
                      builder: (_) => const IconPickerScreen(
                        name: 'Trip',
                        selected: 'flight',
                        color: null,
                      ),
                    ),
                  ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(
        t
            .getSemantics(find.bySemanticsLabel('Plane'))
            .flagsCollection
            .isSelected,
        Tristate.isTrue,
      );
      await t.tap(find.bySemanticsLabel('Holiday'));
      await t.pumpAndSettle();
      expect(got?.id, 'luggage');
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      await t.tap(find.text('Automatic'));
      await t.pumpAndSettle();
      expect(got, isNotNull);
      expect(got!.id, isNull);
      semantics.dispose();
    });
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

  testWidgets('the header shows the icon and tells screen readers its name', (
    t,
  ) async {
    final semantics = t.ensureSemantics();
    await show(t, GroupScreen(app: app, groupId: g.groupId));
    expect(find.text('Plane'), findsNothing);
    expect(find.bySemanticsLabel('Plane'), findsOneWidget);
    expect(find.text('Total'), findsOneWidget);
    semantics.dispose();
  });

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
