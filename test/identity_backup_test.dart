import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teili/core/bytes.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/core/identity_backup.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';

import 'replica_test.dart' show inviteFrom, joinFromInvite, syncInMemory;

/// Quick settings, so the tests don't spend seconds on Argon2id.
const quick = BackupKdf(memoryKiB: 64, iterations: 1);
const password = 'correct horse battery';

void main() {
  group('the file', () {
    IdentityBackup sample() => IdentityBackup(
      seed: List.generate(32, (i) => i),
      name: 'Alice Wonderland',
      lightningAddress: 'alice@wallet.example',
      createdAt: DateTime(2026, 12, 29).millisecondsSinceEpoch,
      groups: [
        {'groupId': 'g1', 'key': toB64Url(List.filled(32, 9)), 'events': []},
      ],
      favorites: {'g1'},
      groupOrder: 'name',
    );

    test('comes back whole with the right password', () async {
      final bytes = await sealBackup(sample(), password, kdf: quick);
      final back = await openBackup(bytes, password);
      expect(back.seed, sample().seed);
      expect(back.name, 'Alice Wonderland');
      expect(back.lightningAddress, 'alice@wallet.example');
      expect(back.createdAt, sample().createdAt);
      expect(back.groups.single['groupId'], 'g1');
      expect(back.favorites, {'g1'});
      expect(back.groupOrder, 'name');
    });

    test('uses Argon2id for phones by default', () async {
      final bytes = await sealBackup(sample(), password);
      final head = ByteData.sublistView(bytes);
      expect(bytes[9], 1);
      expect(head.getUint32(10), 64 * 1024);
      expect(head.getUint32(14), 3);
      expect(bytes[18], 1);
      expect((await openBackup(bytes, password)).name, 'Alice Wonderland');
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('holds no plain text and differs every time', () async {
      final a = await sealBackup(sample(), password, kdf: quick);
      final b = await sealBackup(sample(), password, kdf: quick);
      expect(a, isNot(b));
      final text = latin1.decode(a);
      for (final secret in [
        'Alice',
        'wallet',
        toB64Url(sample().seed),
        toB64Url(List.filled(32, 9)),
        'groupId',
      ]) {
        expect(text.contains(secret), isFalse, reason: secret);
      }
      // Not even compressed plain text: the content is sealed.
      expect(() => gzip.decode(a.sublist(a.length ~/ 2)), throwsA(anything));
    });

    test('tells a wrong password from a damaged file', () async {
      final bytes = await sealBackup(sample(), password, kdf: quick);
      Future<BackupProblem> problem(List<int> b, [String p = password]) async {
        try {
          await openBackup(b, p);
        } on BackupException catch (e) {
          return e.problem;
        }
        fail('opened');
      }

      expect(await problem(bytes, 'wrong horse battery'), isA<BackupProblem>());
      expect(
        await problem(bytes, 'wrong horse battery'),
        BackupProblem.wrongPassword,
      );
      // A changed byte in the content, in the header and a cut-off end.
      final content = Uint8List.fromList(bytes)..[bytes.length - 40] ^= 1;
      expect(await problem(content), BackupProblem.damaged);
      final header = Uint8List.fromList(bytes)..[12] ^= 1;
      expect(await problem(header), BackupProblem.damaged);
      final salt = Uint8List.fromList(bytes)..[20] ^= 1;
      expect(await problem(salt), BackupProblem.damaged);
      expect(await problem(bytes.sublist(0, 60)), BackupProblem.damaged);
      expect(
        await problem(bytes.sublist(0, bytes.length - 1)),
        BackupProblem.damaged,
      );
    });

    test('knows other files and those of newer versions', () async {
      Future<BackupProblem> problem(List<int> b) async {
        try {
          await openBackup(b, password);
        } on BackupException catch (e) {
          return e.problem;
        }
        fail('opened');
      }

      expect(
        await problem(utf8.encode('teili-move:abcdef')),
        BackupProblem.notBackup,
      );
      expect(await problem([0x25, 0x50, 0x44, 0x46]), BackupProblem.notBackup);
      expect(await problem([]), BackupProblem.notBackup);
      final bytes = await sealBackup(sample(), password, kdf: quick);
      expect(looksLikeBackup(bytes), isTrue);
      final newer = Uint8List.fromList(bytes)..[8] = 2;
      expect(await problem(newer), BackupProblem.newer);
      expect(
        () => IdentityBackup.fromJson({
          'v': 2,
          'seed': toB64Url(List.filled(32, 1)),
        }),
        throwsA(
          isA<BackupException>().having(
            (e) => e.problem,
            'problem',
            BackupProblem.newer,
          ),
        ),
      );
    });

    test('needs a password of at least ten characters', () {
      expect(minBackupPasswordLength, 10);
      expect(
        () => sealBackup(sample(), '123456789', kdf: quick),
        throwsArgumentError,
      );
    });

    test('is named by the date only', () {
      expect(
        backupFileName(DateTime(2026, 3, 7)),
        'teili-backup-2026-03-07.teili',
      );
    });
  });

  group('restore', () {
    late Directory dir;
    late Identity alice, bob;

    setUpAll(() async {
      alice = await Identity.generate();
      bob = await Identity.generate();
    });

    setUp(() async {
      FlutterSecureStorage.setMockInitialValues({});
      dir = await Directory.systemTemp.createTemp('teili-backup');
    });
    tearDown(() => dir.delete(recursive: true));

    var phones = 0;
    Future<AppController> phone(Identity who) async {
      final d = Directory('${dir.path}/${phones++}');
      await d.create();
      return AppController(
        identityStore: const IdentityStore(),
        groupStore: GroupStore(d),
        settingsStore: SettingsStore(d),
        backgroundSync: false,
      )..me = who;
    }

    Future<void> bill(AppController app, GroupReplica g, String title) =>
        app.addExpense(
          g,
          title: title,
          amount: 1000,
          payer: app.me.publicKeyHex,
          participants: [app.me.publicKeyHex],
          date: DateTime(2026, 12, 29),
        );

    List<String> titles(GroupReplica g) =>
        [for (final e in g.state.expenses) e.title]..sort();

    /// A group of Alice and Bob with one bill, and Bob's copy of it.
    Future<(AppController, GroupReplica, GroupReplica)> shared() async {
      final old = await phone(alice);
      final g = await old.createGroup('Trip', 'EUR');
      await bill(old, g, 'Hotel');
      final b = await joinFromInvite(bob, 'Bob', inviteFrom(g, alice));
      await syncInMemory(g, b);
      return (old, g, b);
    }

    test('an old backup catches up before it writes', () async {
      final (old, g, b) = await shared();
      final backup = await openBackup(
        await sealBackup(old.identityBackup(), password, kdf: quick),
        password,
      );
      // The lost phone wrote more after the backup and Bob got it.
      await bill(old, g, 'Dinner');
      await syncInMemory(g, b);

      final fresh = await phone(await Identity.generate());
      expect(fresh.backupFit(backup), BackupFit.replace);
      expect(await fresh.restoreBackup(backup), 1);
      expect(fresh.me.publicKeyHex, alice.publicKeyHex);
      final r = fresh.group(g.groupId)!;
      expect(titles(r), ['Hotel']);
      expect(r.catchingUp, isTrue);
      // Nothing of its own until it has caught up.
      await expectLater(
        bill(fresh, r, 'Taxi'),
        throwsA(isA<CatchingUpException>()),
      );

      await syncInMemory(r, b);
      await fresh.caughtUp(r);
      expect(r.catchingUp, isFalse);
      expect(titles(r), ['Dinner', 'Hotel']);
      await bill(fresh, r, 'Taxi');
      await syncInMemory(r, b);
      // Numbered after the lost phone's entries, so nothing splits.
      expect(titles(b), ['Dinner', 'Hotel', 'Taxi']);
      expect(b.versionVector, r.versionVector);
    });

    test('offline it shows everything and keeps waiting', () async {
      final (old, g, _) = await shared();
      final backup = old.identityBackup();
      final fresh = await phone(await Identity.generate());
      await fresh.restoreBackup(backup);
      final r = fresh.group(g.groupId)!;
      expect(titles(r), ['Hotel']);
      expect(r.state.members.length, 2);
      await expectLater(
        fresh.addManagedMember(r, 'Kid'),
        throwsA(isA<CatchingUpException>()),
      );
      // The wait survives a restart of the app.
      final again = GroupReplica.fromJson(
        jsonDecode(jsonEncode(r.toJson())) as Map<String, Object?>,
      );
      expect(again.catchingUp, isTrue);
      expect(titles(again), ['Hotel']);
    });

    test('a group of one person on Wi-Fi only needs no wait', () async {
      final old = await phone(alice);
      final g = await old.createGroup('Me', 'EUR');
      await old.setNostrRelays(g, []);
      await old.addManagedMember(g, 'Kid');
      await bill(old, g, 'Toys');
      final fresh = await phone(await Identity.generate());
      await fresh.restoreBackup(old.identityBackup());
      final r = fresh.group(g.groupId)!;
      expect(r.catchingUp, isFalse);
      expect(r.state.members.values.where((m) => m.managed), hasLength(1));
      await bill(fresh, r, 'Books');
      expect(titles(r), ['Books', 'Toys']);
    });

    test('the same file twice adds nothing and loses nothing', () async {
      final (old, g, b) = await shared();
      final backup = old.identityBackup();
      final fresh = await phone(await Identity.generate());
      await fresh.restoreBackup(backup);
      final r = fresh.group(g.groupId)!;
      await syncInMemory(r, b);
      await fresh.caughtUp(r);
      await bill(fresh, r, 'Taxi');
      final count = r.events.length;

      expect(fresh.backupFit(backup), BackupFit.same);
      expect(await fresh.restoreBackup(backup), 0);
      expect(fresh.group(g.groupId), same(r));
      expect(r.events.length, count);
      expect(r.catchingUp, isFalse);
      expect(titles(r), ['Hotel', 'Taxi']);
    });

    test('two phones as the same member renumber and warn', () async {
      final (old, g, b) = await shared();
      final fresh = await phone(await Identity.generate());
      await fresh.restoreBackup(old.identityBackup());
      final r = fresh.group(g.groupId)!;
      await syncInMemory(r, b);
      await fresh.caughtUp(r);
      // The old phone turns up again and both write at the same time.
      await bill(old, g, 'Old phone');
      await bill(fresh, r, 'New phone');
      expect(fresh.otherPhoneSeenAt, isNull);
      // A backup of the old phone brings its entry to the new one.
      await fresh.restoreBackup(old.identityBackup());
      expect(fresh.otherPhoneSeenAt, isNotNull);
      await syncInMemory(r, g);
      await syncInMemory(r, b);
      for (final copy in [r, g, b]) {
        expect(titles(copy), ['Hotel', 'New phone', 'Old phone']);
      }
      await fresh.dismissOtherPhone();
      expect(fresh.otherPhoneSeenAt, isNull);
    });

    test('another member cannot be restored over groups', () async {
      final (old, _, _) = await shared();
      final busy = await phone(await Identity.generate());
      await busy.createGroup('Mine', 'EUR');
      final backup = old.identityBackup();
      expect(busy.backupFit(backup), BackupFit.blocked);
      await expectLater(busy.restoreBackup(backup), throwsStateError);
      expect(busy.groups.single.state.name, 'Mine');
    });

    test('favorites, the sort order and the name come along', () async {
      final old = await phone(alice);
      old.displayName = 'Alice';
      final g = await old.createGroup('Trip', 'EUR');
      await old.setFavorite(g.groupId, true);
      await old.setGroupOrder(GroupOrder.name);
      final fresh = await phone(await Identity.generate());
      await fresh.restoreBackup(old.identityBackup());
      expect(fresh.displayName, 'Alice');
      expect(fresh.isFavorite(g.groupId), isTrue);
      expect(fresh.groupOrder, GroupOrder.name);
    });

    test('a Lightning address set while waiting goes out after', () async {
      final (old, g, b) = await shared();
      final fresh = await phone(await Identity.generate());
      await fresh.restoreBackup(old.identityBackup());
      final r = fresh.group(g.groupId)!;
      await fresh.setLightningAddress('alice@wallet.example');
      expect(r.state.members[alice.publicKeyHex]!.lightningAddress, isNull);
      await syncInMemory(r, b);
      await fresh.caughtUp(r);
      expect(
        r.state.members[alice.publicKeyHex]!.lightningAddress,
        'alice@wallet.example',
      );
    });

    test('a backup leaves out what only fits the old phone', () async {
      final (old, g, _) = await shared();
      final json = old.identityBackup().groups.single;
      expect(json.containsKey('heldSince'), isFalse);
      expect(json.containsKey('pictureOnRelays'), isFalse);
      expect(json.containsKey('catchingUpSince'), isFalse);
      expect((json['events'] as List).length, g.events.length);
    });
  });
}
