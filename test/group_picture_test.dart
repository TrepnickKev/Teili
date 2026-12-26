import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:teili/core/crypto_box.dart' as box;
import 'package:teili/core/events.dart';
import 'package:teili/core/group_picture.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/sync/frame_channel.dart';
import 'package:teili/sync/nostr_sync.dart';
import 'package:teili/sync/sync_session.dart';

import 'nostr_sync_test.dart' show FakeRelay;
import 'replica_test.dart' show inviteFrom, joinFromInvite, syncInMemory;

Uint8List photo(int size, [int seed = 1]) {
  final r = Random(seed);
  return Uint8List.fromList([for (var i = 0; i < size; i++) r.nextInt(256)]);
}

void main() {
  late Identity alice, bob;
  late GroupReplica a, b;

  setUpAll(() async {
    alice = await Identity.generate();
    bob = await Identity.generate();
  });

  setUp(() async {
    a = await GroupReplica.found(
      creator: alice,
      name: 'Trip',
      creatorName: 'Alice',
    );
    b = await joinFromInvite(bob, 'Bob', inviteFrom(a, alice));
    await syncInMemory(a, b);
  });

  group('chunks', () {
    test('go back together in any order, among others and repeats', () {
      final pic = photo(150 * 1024);
      final chunks = pictureChunks(pic);
      expect(chunks, hasLength(4));
      final other = pictureChunks(photo(1000, 2));
      final mixed = [
        ...other,
        'junk',
        {'h': chunks.first['h'], 'i': 'x'},
        ...chunks.reversed,
        chunks[1],
      ];
      expect(assemblePicture(pictureHash(pic), mixed), pic);
    });

    test('a missing chunk or a changed byte shows nothing', () {
      final pic = photo(100 * 1024);
      final hash = pictureHash(pic);
      final chunks = pictureChunks(pic);
      expect(assemblePicture(hash, chunks.skip(1)), isNull);
      final changed = [
        for (final c in chunks) {...c},
      ];
      final bytes = base64.decode(changed[0]['d']! as String)..[0] ^= 1;
      changed[0]['d'] = base64.encode(bytes);
      expect(assemblePicture(hash, changed), isNull);
      final wrongCount = [
        for (final c in chunks) {...c, 'n': c['i'] == 0 ? 2 : c['n']},
      ];
      expect(assemblePicture(hash, wrongCount), isNull);
    });

    test('every chunk fits the strictest relay with room to spare', () async {
      final key = List<int>.filled(32, 7);
      for (final c in pictureChunks(photo(maxPictureBytes))) {
        final sealed = await box.seal(key, utf8.encode(jsonEncode(c)));
        // The whole relay message adds a few hundred bytes of tags and ids.
        expect(base64.encode(sealed).length, lessThan(100 * 1024));
      }
    });
  });

  group('size cap', () {
    test('a picture above the cap is not sent', () async {
      expect(
        () => pictureChunks(photo(maxPictureBytes + 1)),
        throwsArgumentError,
      );
      expect(
        () => a.setPicture(alice, photo(maxPictureBytes + 1)),
        throwsArgumentError,
      );
    });

    test('an entry naming one above the cap keeps the picture', () async {
      final pic = photo(5000);
      await a.setPicture(alice, pic);
      await a.append(alice, EventType.groupPictureSet, {
        'hash': pictureHash(photo(10)),
        'mime': 'image/jpeg',
        'size': maxPictureBytes + 1,
      });
      expect(a.state.picture!.hash, pictureHash(pic));
      expect(a.picture, pic);
    });
  });

  group('over the Wi-Fi', () {
    test('a picture set on one phone shows on the other', () async {
      final pic = photo(90 * 1024);
      await a.setPicture(alice, pic);
      expect(b.picture, isNull);
      final r = await syncInMemory(b, a);
      expect(r.picture, isTrue);
      expect(b.picture, pic);
      expect(b.pictureMissing, isFalse);
      // Both hold it now, so the next sync carries no picture.
      expect((await syncInMemory(b, a)).picture, isFalse);
    });

    test('bytes that do not match the hash are refused', () async {
      await a.setPicture(alice, photo(2000));
      await syncInMemory(a, b);
      expect(b.picture, isNotNull);
      await a.setPicture(alice, photo(2000, 3));
      await b.merge(a.events);
      expect(b.pictureMissing, isTrue);
      expect(b.offerPicture(photo(2000, 4)), isFalse);
      expect(b.picture, isNull);
      expect(b.offerPicture(photo(2000, 3)), isTrue);
      expect(b.picture, photo(2000, 3));
    });

    test('set and remove at the same time end the same everywhere', () async {
      await a.setPicture(alice, photo(3000));
      await syncInMemory(a, b);
      await a.setPicture(alice, photo(3000, 5));
      await b.append(bob, EventType.groupPictureRemoved, {});
      await syncInMemory(a, b);
      expect(a.state.picture?.hash, b.state.picture?.hash);
      // Whichever won, both show the same, once the bytes are there.
      await syncInMemory(a, b);
      expect(a.picture, b.picture);
    });

    test('a phone with an older version is not bothered', () async {
      // The older version sends no picture fields and reads only the ones
      // it knows. A sync with it works as before.
      await a.setPicture(alice, photo(4000));
      final (mine, old) = memoryChannelPair();
      final frames = StreamIterator(old.frames);
      final run = SyncSession(mine, a).run();
      Future<Map<String, Object?>> read() async {
        await frames.moveNext();
        return jsonDecode(
          utf8.decode(await box.open(a.groupKey, frames.current)),
        ) as Map<String, Object?>;
      }

      Future<void> send(Map<String, Object?> m) async =>
          old.send(await box.seal(a.groupKey, utf8.encode(jsonEncode(m))));

      final vv = await read();
      expect(vv['vv'], isA<Map>());
      await send({'t': 'vv', 'vv': b.versionVector});
      final events = await read();
      final parsed = (events['events'] as List)
          .map(GroupEvent.tryFromJson)
          .whereType<GroupEvent>();
      expect(parsed, isNotEmpty);
      await send({'t': 'events', 'events': <Object?>[]});
      // Reading on lets the session close its side.
      final end = frames.moveNext();
      final r = await run;
      expect(await end, isFalse);
      expect(r.picture, isFalse);
      await frames.cancel();
      await old.close();
    });

    test('entries of a type a version does not know are left out', () {
      final e = a.events.first.toJson()..['type'] = 'groupPictureFromTheFuture';
      expect(GroupEvent.tryFromJson(e), isNull);
    });

    test(
      'the picture is saved with the group, an outdated one is not',
      () async {
        final pic = photo(6000);
        await a.setPicture(alice, pic);
        a.pictureOnRelays['wss://relay'] = PictureOnRelay(pictureHash(pic), 42);
        final copy = GroupReplica.fromJson(
          jsonDecode(jsonEncode(a.toJson())) as Map<String, Object?>,
        );
        expect(copy.picture, pic);
        expect(copy.pictureOnRelays['wss://relay']!.at, 42);
        expect(copy.pictureOnRelays['wss://relay']!.hash, pictureHash(pic));
        await b.merge(a.events);
        await b.append(bob, EventType.groupPictureRemoved, {});
        await a.merge(b.events);
        expect(a.toJson().containsKey('picture'), isFalse);
      },
    );
  });

  group('through a relay', () {
    late FakeRelay relay;
    setUp(() async {
      relay = FakeRelay();
      await relay.start();
    });
    tearDown(() => relay.stop());

    test('a member far away gets it once, and it is not sent again', () async {
      final nostr = NostrSync(timeout: const Duration(seconds: 3));
      final pic = photo(130 * 1024);
      await a.setPicture(alice, pic);
      final first = await nostr.sync(a, [relay.url]);
      expect(first.picture, isTrue);
      final tag = await NostrSync.pictureTagFor(a.groupKey, pictureHash(pic));
      bool hasTag(Map<String, Object?> ev) =>
          (ev['tags'] as List).any((t) => (t as List)[1] == tag);
      expect(relay.stored.where(hasTag), hasLength(4));
      final topic = await NostrSync.topicFor(a.groupKey);
      expect(
        relay.stored.where(hasTag).every((ev) {
          final t = (ev['tags'] as List).map((x) => (x as List)[1]);
          return !t.contains(topic);
        }),
        isTrue,
      );

      final stored = relay.stored.length;
      expect((await nostr.sync(a, [relay.url])).picture, isFalse);
      expect(relay.stored.length, stored);

      final r = await nostr.sync(b, [relay.url]);
      expect(r.picture, isTrue);
      expect(b.picture, pic);
      // Bob saw it there, so he does not put it there again either.
      expect(b.pictureOnRelays.keys, [relay.url]);
      expect((await nostr.sync(b, [relay.url])).picture, isFalse);
      expect(relay.stored.where(hasTag), hasLength(4));
      // The regular fetch never downloads the picture.
      expect(await nostr.fetch(b, [relay.url]), hasLength(a.events.length));
    });

    test('it goes up again once the last time is long ago', () async {
      final nostr = NostrSync(timeout: const Duration(seconds: 3));
      await a.setPicture(alice, photo(1000));
      await nostr.sync(a, [relay.url]);
      final r = a.pictureOnRelays[relay.url]!;
      a.pictureOnRelays[relay.url] = PictureOnRelay(
        r.hash,
        r.at - NostrSync.pictureRefresh.inMilliseconds - 1,
      );
      final before = relay.stored.length;
      expect((await nostr.sync(a, [relay.url])).picture, isTrue);
      expect(relay.stored.length, before + 1);
    });

    test('a relay that refuses it is asked again after a day', () async {
      final nostr = NostrSync(timeout: const Duration(seconds: 3));
      relay.maxContent = 50 * 1024;
      await a.setPicture(alice, photo(1000));
      await a.setPicture(alice, photo(60 * 1024, 9));
      final hash = pictureHash(photo(60 * 1024, 9));
      expect((await nostr.sync(a, [relay.url])).picture, isTrue);
      expect(a.pictureOnRelays[relay.url]!.failures, 1);
      // Not on every round.
      final tag = await NostrSync.pictureTagFor(a.groupKey, hash);
      bool hasTag(Map<String, Object?> ev) =>
          (ev['tags'] as List).any((t) => (t as List)[1] == tag);
      expect((await nostr.sync(a, [relay.url])).picture, isFalse);
      // A day later it tries again, and after that waits the full time.
      final r = a.pictureOnRelays[relay.url]!;
      a.pictureOnRelays[relay.url] = PictureOnRelay(
        r.hash,
        r.at - const Duration(days: 1).inMilliseconds - 1,
        failures: r.failures,
      );
      await nostr.sync(a, [relay.url]);
      expect(a.pictureOnRelays[relay.url]!.failures, 2);
      expect(
        a.pictureOnRelays[relay.url]!.wait(NostrSync.pictureRefresh),
        NostrSync.pictureRefresh,
      );
      // The small chunk got through each time, the big ones never.
      expect(relay.stored.where(hasTag), hasLength(2));
    });

    test(
      'a record for an older picture does not hold back a new one',
      () async {
        final nostr = NostrSync(timeout: const Duration(seconds: 3));
        await a.setPicture(alice, photo(1000));
        await nostr.sync(a, [relay.url]);
        await a.setPicture(alice, photo(1000, 7));
        final before = relay.stored.length;
        expect((await nostr.sync(a, [relay.url])).picture, isTrue);
        expect(relay.stored.length, before + 2);
      },
    );

    test('no answer about the picture leaves the bills synced', () async {
      final nostr = NostrSync(timeout: const Duration(milliseconds: 500));
      final pic = photo(1000);
      await a.setPicture(alice, pic);
      await nostr.sync(a, [relay.url]);
      relay.silentTags.add(
        await NostrSync.pictureTagFor(a.groupKey, pictureHash(pic)),
      );
      final r = await nostr.sync(b, [relay.url]);
      expect(r.received, greaterThan(0));
      expect(r.picture, isFalse);
      expect(b.pictureMissing, isTrue);
    });
  });
}
