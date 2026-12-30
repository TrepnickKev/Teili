import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teili/core/bytes.dart';
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/core/identity_backup.dart';
import 'package:teili/core/invite.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';
import 'package:teili/sync/lan_sync.dart';
import 'package:teili/sync/nostr_sync.dart';

import 'nostr_sync_test.dart' show FakeRelay;
import 'replica_test.dart' show inviteFrom, joinFromInvite, syncInMemory;

const testRelay = 'wss://relay.test';

/// Quick settings, so the tests don't spend seconds on Argon2id.
const quick = BackupKdf(memoryKiB: 64, iterations: 1);
const password = 'correct horse battery';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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

    test('refuses key settings far above its own', () async {
      final bytes = await sealBackup(sample(), password, kdf: quick);
      Future<BackupProblem> withHeader(int memory, int iterations) async {
        final b = Uint8List.fromList(bytes);
        ByteData.sublistView(b)
          ..setUint32(10, memory)
          ..setUint32(14, iterations);
        // A made-up header with a fitting sum, which anyone can compute.
        const sumAt = 19 + 16 + 24 + 16;
        final sum = await Sha256().hash(b.sublist(0, sumAt));
        b.setRange(sumAt, sumAt + 8, sum.bytes);
        try {
          await openBackup(b, password);
        } on BackupException catch (e) {
          return e.problem;
        }
        fail('opened');
      }

      final watch = Stopwatch()..start();
      expect(await withHeader(1024 * 1024, 3), BackupProblem.damaged);
      expect(await withHeader(64 * 1024, 64), BackupProblem.damaged);
      expect(await withHeader(256 * 1024 + 1, 1), BackupProblem.damaged);
      expect(await withHeader(64 * 1024, 11), BackupProblem.damaged);
      // Turned down before any memory was reserved.
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
      expect(
        () => sealBackup(
          sample(),
          password,
          kdf: const BackupKdf(memoryKiB: 512 * 1024),
        ),
        throwsArgumentError,
      );
      expect(const BackupKdf().sensible, isTrue);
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

    late FakeRelay relay;
    setUp(() async {
      relay = FakeRelay();
      await relay.start();
    });
    tearDown(() => relay.stop());

    var phones = 0;
    Future<AppController> phone(Identity who, {Directory? folder}) async {
      final d = folder ?? Directory('${dir.path}/${phones++}');
      await d.create();
      return AppController(
        identityStore: const IdentityStore(),
        groupStore: GroupStore(d),
        settingsStore: SettingsStore(d),
        backgroundSync: false,
        nostr: NostrSync(
          timeout: const Duration(seconds: 3),
          connect: (_) => WebSocket.connect(relay.url),
        ),
      )..me = who;
    }

    /// Bob's phone, listening on the Wi-Fi with [b].
    Future<(String, int)> listen(GroupReplica b) async {
      final tag = await lanTagFor(b.groupKey);
      final server = await LanSyncServer.start(
        lookup: (t) async => t == tag ? b : null,
      );
      addTearDown(server.stop);
      return ('127.0.0.1', server.port);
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

    /// A group of Alice and Bob with one bill, and Bob's copy of it. It
    /// uses the fake relay, which holds nothing yet.
    Future<(AppController, GroupReplica, GroupReplica)> shared() async {
      final old = await phone(alice);
      final g = await old.createGroup('Trip', 'EUR');
      await old.setNostrRelays(g, [testRelay]);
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
      expect(await fresh.backupFit(backup), BackupFit.replace);
      expect((await fresh.restoreBackup(backup)).added, 1);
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
      expect(g.state.nostrRelays, isEmpty);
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

      expect(await fresh.backupFit(backup), BackupFit.same);
      expect((await fresh.restoreBackup(backup)).added, 0);
      expect(fresh.group(g.groupId), same(r));
      expect(r.events.length, count);
      expect(r.catchingUp, isFalse);
      expect(titles(r), ['Hotel', 'Taxi']);
    });

    test('two phones as the same member keep both and warn', () async {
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
      expect(await busy.backupFit(backup), BackupFit.blocked);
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

    test('an empty relay does not end the wait, a member phone does', () async {
      final (old, g, b) = await shared();
      final backup = old.identityBackup();
      // The lost phone wrote more after the backup and only Bob got it.
      await bill(old, g, 'Dinner');
      await syncInMemory(g, b);
      expect(relay.stored, isEmpty);

      final fresh = await phone(await Identity.generate());
      await fresh.restoreBackup(backup);
      final r = fresh.group(g.groupId)!;
      // The relay answers but holds nothing, so it proves nothing.
      expect(await fresh.syncNow(r), 0);
      expect(r.catchingUp, isTrue);
      // Only read while waiting: nothing old went onto the relay.
      expect(relay.stored, isEmpty);

      final (host, port) = await listen(b);
      await fresh.syncWith(r, host, port);
      expect(r.catchingUp, isFalse);
      expect(titles(r), ['Dinner', 'Hotel']);
      await bill(fresh, r, 'Taxi');
      await syncInMemory(r, b);
      await syncInMemory(g, b);
      for (final copy in [r, b, g]) {
        expect(titles(copy), ['Dinner', 'Hotel', 'Taxi']);
        expect(copy.versionVector, b.versionVector);
      }
    });

    test('a relay that still has the backup ends the wait', () async {
      final (old, g, b) = await shared();
      final backup = old.identityBackup();
      await bill(old, g, 'Dinner');
      // The lost phone put everything on the relay before it was lost.
      expect(await old.syncNow(g), isNotNull);
      expect(relay.stored, isNotEmpty);

      final fresh = await phone(await Identity.generate());
      await fresh.restoreBackup(backup);
      final r = fresh.group(g.groupId)!;
      expect(await fresh.syncNow(r), 1);
      expect(r.catchingUp, isFalse);
      expect(titles(r), ['Dinner', 'Hotel']);
      await bill(fresh, r, 'Taxi');
      await syncInMemory(r, b);
      expect(titles(b), ['Dinner', 'Hotel', 'Taxi']);
    });

    test('only the backup or newer own entries prove a relay', () async {
      final (old, g, b) = await shared();
      final backup = old.identityBackup();
      await bill(old, g, 'Dinner');
      final dinner = g.events.reduce(
        (a, e) => GroupEvent.compare(e, a) > 0 ? e : a,
      );
      final fresh = await phone(await Identity.generate());
      await fresh.restoreBackup(backup);
      final r = fresh.group(g.groupId)!;
      final older = r.events.where((e) => e.id != r.catchUpAnchor);
      expect(r.relayCoversBackup({}, alice.publicKeyHex), isFalse);
      // An entry from before the backup only, the newest one dropped.
      expect(
        r.relayCoversBackup({older.first.id}, alice.publicKeyHex),
        isFalse,
      );
      expect(
        r.relayCoversBackup({r.catchUpAnchor!}, alice.publicKeyHex),
        isTrue,
      );
      await r.merge([dinner]);
      expect(r.relayCoversBackup({dinner.id}, alice.publicKeyHex), isTrue);
      // The wait survives a restart with what it compares against.
      final again = GroupReplica.fromJson(
        jsonDecode(jsonEncode(r.toJson())) as Map<String, Object?>,
      );
      expect(again.catchUpAnchor, r.catchUpAnchor);
      expect(again.catchUpOwnSeq, r.catchUpOwnSeq);
    });

    test('after a while the person may write anyway', () async {
      final (old, g, _) = await shared();
      final fresh = await phone(await Identity.generate());
      await fresh.restoreBackup(old.identityBackup());
      final r = fresh.group(g.groupId)!;
      expect(r.mayWriteAnyway, isFalse);
      final was = GroupReplica.now;
      final at = was();
      GroupReplica.now = () => at + const Duration(minutes: 31).inMilliseconds;
      addTearDown(() => GroupReplica.now = was);
      expect(r.mayWriteAnyway, isTrue);
      await fresh.writeAnyway(r);
      expect(r.catchingUp, isFalse);
      await bill(fresh, r, 'Taxi');
      expect(titles(r), ['Hotel', 'Taxi']);
    });

    test('joining again while waiting says so', () async {
      final (old, g, b) = await shared();
      await g.append(alice, EventType.memberLeft, {});
      await syncInMemory(g, b);
      final fresh = await phone(await Identity.generate());
      await fresh.restoreBackup(old.identityBackup());
      // Bob invites Alice back, but his phone cannot be reached.
      await expectLater(
        fresh.joinFromInvite(inviteFrom(b, bob)),
        throwsA(isA<CatchingUpException>()),
      );
      final r = fresh.group(g.groupId)!;
      expect(r.state.isActiveMember(alice.publicKeyHex), isFalse);
    });

    test('a newer Lightning address of the old phone stays', () async {
      final (old, g, b) = await shared();
      await old.setLightningAddress('old@wallet.example');
      await syncInMemory(g, b);
      final backup = old.identityBackup();
      await old.setLightningAddress('new@wallet.example');
      await syncInMemory(g, b);

      final fresh = await phone(await Identity.generate());
      await fresh.restoreBackup(backup);
      expect(fresh.lightningAddress, 'old@wallet.example');
      final r = fresh.group(g.groupId)!;
      final (host, port) = await listen(b);
      await fresh.syncWith(r, host, port);
      expect(r.catchingUp, isFalse);
      expect(fresh.lightningAddress, 'new@wallet.example');
      expect(
        r.state.members[alice.publicKeyHex]!.lightningAddress,
        'new@wallet.example',
      );
    });

    test('rejoining on the same phone renumbers without a warning', () async {
      final (old, g, b) = await shared();
      expect(await old.syncNow(g), isNotNull);
      await old.deleteGroupLocally(g.groupId);
      // Joined again from an invite, so the fresh copy counts from 1, and
      // the relay brings the old entries with the same numbers.
      final inv = inviteFrom(b, bob);
      await old.joinFromInvite(
        Invite(
          groupId: inv.groupId,
          groupName: inv.groupName,
          groupKey: inv.groupKey,
          inviter: inv.inviter,
          lamport: inv.lamport,
          relays: [testRelay],
        ),
      );
      final again = old.group(g.groupId)!;
      expect(again.state.isActiveMember(alice.publicKeyHex), isTrue);
      expect(titles(again), ['Hotel']);
      expect(again.versionVector, g.versionVector);
      expect(old.otherPhoneSeenAt, isNull);
    });

    test('forged entries are left out and counted', () async {
      final (old, g, _) = await shared();
      final backup = old.identityBackup();
      final json = jsonDecode(jsonEncode(backup.toJson())) as Map;
      final events = (json['groups'] as List).single['events'] as List;
      final hotel = events.firstWhere(
        (e) => e['type'] == EventType.expenseAdded.name,
      ) as Map;
      hotel['ts'] = (hotel['ts'] as int) + 1;
      final forged = IdentityBackup.fromJson(json.cast());
      final fresh = await phone(await Identity.generate());
      final result = await fresh.restoreBackup(forged);
      expect(result.dropped, 1);
      final r = fresh.group(g.groupId)!;
      expect(titles(r), isEmpty);
      expect(r.state.members, hasLength(2));
    });

    test('a restore cut short is finished by restoring again', () async {
      final (old, g, _) = await shared();
      final backup = old.identityBackup();
      // What a restore killed after its groups leaves behind.
      final d = Directory('${dir.path}/cut');
      await d.create();
      await SettingsStore(d).setRestoringMember(alice.publicKeyHex);
      final copy = GroupReplica.fromJson({
        ...backup.groups.single,
        'heldSince': 0,
      })..startCatchUp(alice.publicKeyHex);
      await GroupStore(d).save(copy);

      final fresh = await phone(await Identity.generate(), folder: d);
      await fresh.init();
      addTearDown(fresh.dispose);
      expect(fresh.me.publicKeyHex, isNot(alice.publicKeyHex));
      expect(fresh.restoreUnfinished, isTrue);
      expect(fresh.groups, hasLength(1));
      expect(await fresh.backupFit(backup), BackupFit.replace);
      // Another member's file is still refused over these groups.
      final other = await phone(bob);
      await other.createGroup('Bob', 'EUR');
      expect(await fresh.backupFit(other.identityBackup()), BackupFit.blocked);

      await fresh.restoreBackup(backup);
      expect(fresh.me.publicKeyHex, alice.publicKeyHex);
      expect(fresh.restoreUnfinished, isFalse);
      expect(await SettingsStore(d).restoringMember(), isNull);
      expect(titles(fresh.group(g.groupId)!), ['Hotel']);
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
