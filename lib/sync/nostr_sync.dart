import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bip340/bip340.dart' as schnorr;
import 'package:cryptography/cryptography.dart';

import '../core/bytes.dart';
import '../core/crypto_box.dart' as box;
import '../core/events.dart';
import '../core/group_replica.dart';
import 'sync_session.dart';

/// Optional sync through public Nostr relays, for members who are not nearby.
///
/// The relay is treated as one more (untrusted) replica: we fetch what it
/// holds for the group, merge it, then publish whatever it is missing.
/// Relays only ever see:
/// - a topic tag derived from the group key (not the group id),
/// - ciphertext sealed with the group key,
/// - a fresh throwaway Nostr key per published event,
/// - a NIP-40 expiry, after which relays may drop the event.
/// Any member who syncs re-publishes expired events, so the data stays
/// available while the group is in use and fades once everyone deletes it.
class NostrSync {
  NostrSync({
    this.timeout = const Duration(seconds: 10),
    this.retention = const Duration(days: 90),
    Future<WebSocket> Function(String url)? connect,
  }) : _connect = connect ?? WebSocket.connect;

  /// Regular (stored) event kind used for Tabkin entries.
  static const kind = 4370;

  static const defaultRelays = [
    'wss://relay.damus.io',
    'wss://nos.lol',
    'wss://relay.primal.net',
  ];

  final Duration timeout;
  final Duration retention;
  final Future<WebSocket> Function(String url) _connect;

  /// Entries asked for per request. Relays cap how many they return, so
  /// older entries are fetched page by page.
  static const pageSize = 500;

  /// Upper bound on pages per fetch, so a misbehaving relay cannot keep a
  /// sync going forever.
  static const maxPages = 40;

  /// Fewer entries than this in a page means the relay had no more.
  static const minRelayCap = 100;

  /// Syncs [replica] with every relay in [relays]. A relay that fails is
  /// skipped; the result adds up all relays that worked. `received` counts
  /// every entry merged, even from a relay that failed later on, so callers
  /// know to save. Throws only if no relay worked and nothing was merged.
  Future<SyncResult> sync(GroupReplica replica, List<String> relays) async {
    final topic = await topicFor(replica.groupKey);
    final before = replica.events.length;
    var sent = 0;
    Object? lastError;
    var anyOk = false;
    for (final url in relays) {
      try {
        sent += await _syncOne(url, replica, topic);
        anyOk = true;
      } catch (e) {
        lastError = e;
      }
    }
    final received = replica.events.length - before;
    if (!anyOk && relays.isNotEmpty && received == 0) {
      throw SyncException('No relay reachable: $lastError');
    }
    return SyncResult(sent: sent, received: received);
  }

  /// Fetches the group's entries from [relays] without merging or publishing
  /// anything. Used by the background check while the app is closed. Relays
  /// that fail are skipped; throws only if none answers.
  Future<List<GroupEvent>> fetch(
    GroupReplica replica,
    List<String> relays,
  ) async {
    final topic = await topicFor(replica.groupKey);
    final byId = <String, GroupEvent>{};
    Object? lastError;
    var anyOk = false;
    for (final url in relays) {
      try {
        final ws = await _connect(url).timeout(timeout);
        final messages = StreamIterator(ws.map((m) => jsonDecode(m as String)));
        try {
          for (final e in await _fetch(ws, messages, replica.groupKey, topic)) {
            byId[e.id] = e;
          }
          anyOk = true;
        } finally {
          await messages.cancel();
          await ws.close();
        }
      } catch (e) {
        lastError = e;
      }
    }
    if (!anyOk && relays.isNotEmpty) {
      throw SyncException('No relay reachable: $lastError');
    }
    return byId.values.toList();
  }

  /// Tag that lets members find their group's entries without revealing
  /// the group id. Only holders of the group key can compute it.
  static Future<String> topicFor(List<int> groupKey) async {
    final h = await Sha256().hash([
      ...utf8.encode('tabkin-topic-v1'),
      ...groupKey,
    ]);
    return toHex(h.bytes);
  }

  /// Returns how many entries the relay accepted.
  Future<int> _syncOne(String url, GroupReplica replica, String topic) async {
    final ws = await _connect(url).timeout(timeout);
    final messages = StreamIterator(ws.map((m) => jsonDecode(m as String)));
    try {
      // 1. Fetch everything the relay holds for this group.
      final remote = await _fetch(ws, messages, replica.groupKey, topic);
      await replica.merge(remote);

      // 2. Publish what the relay does not have yet.
      final onRelay = {for (final e in remote) e.id};
      final missing = replica.events
          .where((e) => !onRelay.contains(e.id))
          .toList();
      final pending = <String>{};
      for (final e in missing) {
        final ev = await _wrap(replica.groupKey, topic, e);
        pending.add(ev['id'] as String);
        ws.add(jsonEncode(['EVENT', ev]));
      }
      var accepted = 0;
      try {
        while (pending.isNotEmpty &&
            await messages.moveNext().timeout(timeout)) {
          final m = messages.current;
          if (m is List && m.length >= 3 && m[0] == 'OK') {
            if (pending.remove(m[1]) && m[2] == true) accepted++;
          }
        }
      } on TimeoutException {
        // Some relays do not confirm every entry. What was merged above
        // still counts; unconfirmed entries go out again next time.
      }
      return accepted;
    } finally {
      await messages.cancel();
      await ws.close();
    }
  }

  /// Asks the relay for every entry under [topic] and decrypts them.
  /// Relays return newest first and stop at their own limit, so this asks
  /// again for entries up to the oldest one seen until a page brings
  /// nothing new.
  Future<List<GroupEvent>> _fetch(
    WebSocket ws,
    StreamIterator<Object?> messages,
    List<int> groupKey,
    String topic,
  ) async {
    final seen = <String>{};
    final remote = <GroupEvent>[];
    int? until;
    for (var page = 0; page < maxPages; page++) {
      final subId = toHex(SecretKeyData.random(length: 8).bytes);
      ws.add(
        jsonEncode([
          'REQ',
          subId,
          {
            'kinds': [kind],
            '#t': [topic],
            'limit': pageSize,
            'until': ?until,
          },
        ]),
      );
      var count = 0;
      var fresh = 0;
      int? oldest;
      while (await messages.moveNext().timeout(timeout)) {
        final m = messages.current;
        if (m is! List || m.length < 2 || m[1] != subId) continue;
        if (m[0] == 'EOSE' || m[0] == 'CLOSED') break;
        if (m[0] != 'EVENT' || m.length < 3 || m[2] is! Map) continue;
        final raw = m[2] as Map;
        count++;
        final createdAt = raw['created_at'];
        if (createdAt is int && (oldest == null || createdAt < oldest)) {
          oldest = createdAt;
        }
        if (!seen.add('${raw['id']}')) continue;
        fresh++;
        final e = await _open(groupKey, raw);
        if (e != null) remote.add(e);
      }
      ws.add(jsonEncode(['CLOSE', subId]));
      // Some relays cap a page below [pageSize], so only a very short page
      // counts as the last one. `until` is inclusive, so the next page
      // repeats the oldest second; a page with nothing new ends the loop.
      if (count < minRelayCap || fresh == 0 || oldest == null) break;
      until = oldest;
    }
    return remote;
  }

  Future<Map<String, Object?>> _wrap(
    List<int> groupKey,
    String topic,
    GroupEvent e,
  ) async {
    final secret = toHex(SecretKeyData.random(length: 32).bytes);
    final pubkey = schnorr.getPublicKey(secret);
    final createdAt = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final content = base64.encode(
      await box.seal(groupKey, utf8.encode(jsonEncode(e.toJson()))),
    );
    final tags = [
      ['t', topic],
      ['expiration', '${createdAt + retention.inSeconds}'],
    ];
    final id = await nostrEventId(pubkey, createdAt, kind, tags, content);
    final aux = toHex(SecretKeyData.random(length: 32).bytes);
    return {
      'id': id,
      'pubkey': pubkey,
      'created_at': createdAt,
      'kind': kind,
      'tags': tags,
      'content': content,
      'sig': schnorr.sign(secret, id, aux),
    };
  }

  /// Decrypts a relay event. Anything that does not open with the group key
  /// is ignored; the inner event's own signature is checked on merge.
  static Future<GroupEvent?> _open(List<int> groupKey, Object? raw) async {
    try {
      final content = (raw as Map)['content'] as String;
      final plain = await box.open(groupKey, base64.decode(content));
      return GroupEvent.tryFromJson(jsonDecode(utf8.decode(plain)));
    } catch (_) {
      return null;
    }
  }
}

/// NIP-01 event id: sha256 of the serialized [0, pubkey, created_at, kind, tags, content].
Future<String> nostrEventId(
  String pubkey,
  int createdAt,
  int kind,
  List<List<String>> tags,
  String content,
) async {
  final serialized = jsonEncode([0, pubkey, createdAt, kind, tags, content]);
  return toHex((await Sha256().hash(utf8.encode(serialized))).bytes);
}
