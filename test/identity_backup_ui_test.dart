import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:teili/core/group_replica.dart';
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
    final secure = <bool>[];
    final normalized = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = call.arguments as Map<Object?, Object?>;
          switch (call.method) {
            case 'secure':
              secure.add(args['on'] == true);
              return null;
            case 'nfc':
              normalized.add(args['text'] as String);
              return args['text'];
            default:
              saved.add(args);
              return true;
          }
        });
    backupKdfForFiles = const BackupKdf(memoryKiB: 64, iterations: 1);
    addTearDown(() => backupKdfForFiles = const BackupKdf());
    await t.runAsync(() => app.createGroup('Trip', 'EUR'));
    await pump(t, IdentityScreen(app: app));
    await t.tap(find.text('Back up to a file'));
    await t.pumpAndSettle();
    expect(find.textContaining('Nobody can recover'), findsOneWidget);
    // No screenshots while the password is on screen.
    expect(secure, [true]);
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
    expect(secure, [true, false]);
    expect(normalized, ['long enough secret']);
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
    g.startCatchUp(app.me.publicKeyHex);
    await pump(
      t,
      GroupScreen(app: app, groupId: g.groupId),
      lang: 'de',
    );
    await t.pumpAndSettle();
    expect(find.textContaining('kam aus einer Sicherung'), findsOneWidget);
    // Not offered right after the restore.
    expect(find.text('Trotzdem ändern'), findsNothing);
    await t.scrollUntilVisible(
      find.text('Hotel'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Hotel'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    await t.longPress(find.text('Hotel'));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('after a while a waiting group can be changed anyway', (t) async {
    final g = (await t.runAsync(() => app.createGroup('Trip', 'EUR')))!;
    g.startCatchUp(app.me.publicKeyHex);
    final was = GroupReplica.now;
    final at = was();
    GroupReplica.now = () => at + const Duration(hours: 1).inMilliseconds;
    addTearDown(() => GroupReplica.now = was);
    await pump(t, GroupScreen(app: app, groupId: g.groupId));
    await t.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsNothing);
    await t.tap(find.text('Change anyway'));
    await t.pumpAndSettle();
    expect(find.text('Change the group anyway?'), findsOneWidget);
    expect(find.textContaining('keep every entry'), findsOneWidget);
    await t.runAsync(() async {
      await t.tap(find.text('Change anyway').last);
      for (var i = 0; i < 50 && g.catchingUp; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await t.pumpAndSettle();
    expect(g.catchingUp, isFalse);
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  testWidgets('a file that does not read back whole is not taken as saved', (
    t,
  ) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'save') {
            throw PlatformException(code: 'io', message: 'verify');
          }
          if (call.method == 'nfc') {
            return (call.arguments as Map)['text'];
          }
          return null;
        });
    backupKdfForFiles = const BackupKdf(memoryKiB: 64, iterations: 1);
    addTearDown(() => backupKdfForFiles = const BackupKdf());
    await pump(t, IdentityScreen(app: app));
    await t.tap(find.text('Back up to a file'));
    await t.pumpAndSettle();
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'long enough secret');
    await t.enterText(fields.at(1), 'long enough secret');
    await t.pump();
    await t.runAsync(() async {
      await t.tap(find.text('Save'));
      for (var i = 0; i < 100; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await t.pump();
        if (find.textContaining('read back').evaluate().isNotEmpty) break;
      }
    });
    expect(find.textContaining('could not be read back'), findsOneWidget);
    expect(app.lastBackupAt, isNull);
    expect(find.text('Not backed up yet'), findsOneWidget);
  });

  testWidgets('the welcome screen tells how the restore went', (t) async {
    final other = AppController(
      identityStore: const IdentityStore(),
      groupStore: GroupStore(Directory('${dir.path}/old')..createSync()),
      settingsStore: SettingsStore(Directory('${dir.path}/old')),
      backgroundSync: false,
    )..me = await Identity.generate();
    other.displayName = 'Kim';
    final backup = (await t.runAsync(() async {
      final g = await other.createGroup('Trip', 'EUR');
      await other.setNostrRelays(g, ['wss://relay.test']);
      return other.identityBackup();
    }))!;
    // Like the app: the welcome screen until there is a name.
    await t.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ListenableBuilder(
          listenable: app,
          builder: (context, _) => app.displayName.isEmpty
              ? Scaffold(
                  body: Builder(
                    builder: (context) => TextButton(
                      onPressed: () => confirmAndRestore(context, app, backup),
                      child: const Text('welcome'),
                    ),
                  ),
                )
              : const Scaffold(body: Text('home')),
        ),
      ),
    );
    await t.tap(find.text('welcome'));
    await t.pumpAndSettle();
    await t.runAsync(() async {
      await t.tap(find.text('Restore'));
      for (var i = 0; i < 400 && find.text('home').evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await t.pump();
      }
      final tmp = File('${dir.path}/settings.json.tmp');
      for (var i = 0; i < 50 && (i < 3 || tmp.existsSync()); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await t.pump();
      }
    });
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('home'), findsOneWidget);
    expect(find.textContaining('catch up with the others'), findsOneWidget);
  });
}
