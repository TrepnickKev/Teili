import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/core/identity_backup.dart';
import 'package:teili/l10n/app_localizations.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';
import 'package:teili/ui/backup_file.dart';
import 'package:teili/ui/group_screen.dart';
import 'package:teili/ui/identity_screen.dart';

void main() {
  late Directory dir;
  late AppController app;
  const channel = MethodChannel('teili/backup');

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('teili-backup-ui');
    app = AppController(
      identityStore: const IdentityStore(),
      groupStore: GroupStore(dir),
      settingsStore: SettingsStore(dir),
      backgroundSync: false,
    )..me = await Identity.generate();
  });
  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await dir.delete(recursive: true);
  });

  Future<void> pump(WidgetTester t, Widget home, {String lang = 'en'}) async {
    await t.pumpWidget(
      MaterialApp(
        locale: Locale(lang),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    );
    await t.pump();
  }

  void narrowAndLarge(WidgetTester t) {
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  }

  testWidgets('the identity offers a backup and a restore from a file', (
    t,
  ) async {
    narrowAndLarge(t);
    await pump(t, IdentityScreen(app: app), lang: 'de');
    await t.scrollUntilVisible(
      find.text('Aus einer Datei wiederherstellen'),
      100,
    );
    expect(find.text('In einer Datei sichern'), findsOneWidget);
    expect(find.text('Noch nicht gesichert'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a backup needs the same long password twice and saves', (
    t,
  ) async {
    final saved = <Map<Object?, Object?>>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          saved.add(call.arguments as Map<Object?, Object?>);
          return true;
        });
    backupKdfForFiles = const BackupKdf(memoryKiB: 64, iterations: 1);
    addTearDown(() => backupKdfForFiles = const BackupKdf());
    await t.runAsync(() => app.createGroup('Trip', 'EUR'));
    await pump(t, IdentityScreen(app: app));
    await t.tap(find.text('Back up to a file'));
    await t.pumpAndSettle();
    expect(find.textContaining('Nobody can recover'), findsOneWidget);
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'short');
    await t.pump();
    expect(find.text('At least 10 characters'), findsOneWidget);
    await t.enterText(fields.at(0), 'long enough secret');
    await t.enterText(fields.at(1), 'long enough secreT');
    await t.pump();
    expect(find.text('The two entries differ'), findsOneWidget);
    await t.enterText(fields.at(1), 'long enough secret');
    await t.pump();
    await t.runAsync(() async {
      await t.tap(find.text('Save'));
      for (var i = 0; i < 100 && app.lastBackupAt == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await t.pump();
      }
      // Lets the date reach the settings file before the folder goes.
      final tmp = File('${dir.path}/settings.json.tmp');
      for (var i = 0; i < 50 && (i < 3 || tmp.existsSync()); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await t.pump();
      }
    });
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(saved, hasLength(1));
    expect(
      saved.single['name'],
      matches(r'^teili-backup-\d{4}-\d\d-\d\d\.teili$'),
    );
    final bytes = saved.single['bytes'] as Uint8List;
    expect(looksLikeBackup(bytes), isTrue);
    expect(app.lastBackupAt, isNotNull);
    expect(find.textContaining('Last backup on'), findsOneWidget);
    final back = await t.runAsync(
      () => openBackup(bytes, 'long enough secret'),
    );
    expect(back!.groups, hasLength(1));
  });

  testWidgets('a restored group shows its bills but waits to change', (
    t,
  ) async {
    narrowAndLarge(t);
    final g = (await t.runAsync(() async {
      final g = await app.createGroup('Trip', 'EUR');
      await app.addExpense(
        g,
        title: 'Hotel',
        amount: 1000,
        payer: app.me.publicKeyHex,
        participants: [app.me.publicKeyHex],
        date: DateTime(2026, 12, 29),
      );
      return g;
    }))!;
    g.catchingUpSince = 1;
    await pump(
      t,
      GroupScreen(app: app, groupId: g.groupId),
      lang: 'de',
    );
    await t.pumpAndSettle();
    expect(find.textContaining('kam aus einer Sicherung'), findsOneWidget);
    await t.drag(find.byType(NestedScrollView), const Offset(0, -500));
    await t.pumpAndSettle();
    expect(find.text('Hotel'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    await t.longPress(find.text('Hotel'));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(t.takeException(), isNull);
  });
}
