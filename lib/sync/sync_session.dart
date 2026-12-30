import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../core/bytes.dart';
import '../core/crypto_box.dart' as box;
import '../core/events.dart';
import '../core/group_replica.dart';
import 'frame_channel.dart';

class SyncResult {
  const SyncResult({
    required this.sent,
    required this.received,
    this.picture = false,
  });
  final int sent;

  /// New, valid events merged into the local replica.
  final int received;

  /// True if the group picture arrived, or what this phone knows about it
  /// changed, so the replica needs saving even when [received] is 0.
  final bool picture;

  @override
  String toString() =>
      'SyncResult(sent: $sent, received: $received, picture: $picture)';
}

/// One anti-entropy round between two replicas of the same group:
/// 1. both send their version vector,
/// 2. both send the events the other is missing,
/// 3. both merge what they received.
/// The group picture rides along: each side names the picture it holds in
/// its version vector message, and the other sends its own with the events
/// if it holds a different one. Older versions ignore both fields.
/// Every message after the hello is encrypted with the group key, so a
/// peer without the key learns nothing beyond the group id.
///
/// A version vector cannot tell two different entries of one author with
/// the same number apart (see [GroupReplica.maxPerNumber]). So phones that
/// say they can (`sums` in the version vector message) also send, with the
/// events, a short hash per author over the ids of the entries both say
/// they hold. Where one differs, they swap the ids of those entries and
/// then the entries the other lacks. Older versions send no `sums` and get
/// none of this, so they sync as before.
class SyncSession {
  SyncSession(
    this.channel,
    this.replica, {
    this.timeout = const Duration(seconds: 20),
    @visibleForTesting this.asOldVersion = false,
  });

  /// Talks like version 0.6.1 and older, without `sums`. For tests.
  final bool asOldVersion;

  final FrameChannel channel;
  final GroupReplica replica;
  final Duration timeout;

  Future<SyncResult> run() async {
    final incoming = StreamIterator(channel.frames);
    try {
      final mine = replica.picture;
      final myHash = mine == null ? null : replica.state.picture!.hash;
      final myVv = replica.versionVector;
      await _sendSealed({
        't': 'vv',
        'vv': myVv,
        'picture': ?myHash,
        if (!asOldVersion) 'sums': 1,
      });
      final vvMsg = await _receiveSealed(incoming, 'vv');
      final remoteVv = Map<String, int>.from(vvMsg['vv'] as Map);
      final peerSums = vvMsg['sums'] == 1 && !asOldVersion;

      // Up to where both say they hold the entries of each author.
      final shared = {
        for (final MapEntry(:key, :value) in myVv.entries)
          if (value > 0 && (remoteVv[key] ?? 0) > 0)
            key: value < remoteVv[key]! ? value : remoteVv[key]!,
      };
      final toSend = replica.missingFor(remoteVv);
      final mySums = {
        if (peerSums)
          for (final MapEntry(:key, :value) in shared.entries)
            key: await idSum(replica.entriesOf(key, value)),
      };
      await _sendSealed({
        't': 'events',
        'events': [for (final e in toSend) e.toJson()],
        if (peerSums) 'sums': mySums,
        // After the events, so a peer that only wants those reads them first.
        if (mine != null && vvMsg['picture'] != myHash)
          'picture': base64.encode(mine),
      });
      final evMsg = await _receiveSealed(incoming, 'events');
      final received = (evMsg['events'] as List)
          .map(GroupEvent.tryFromJson)
          .whereType<GroupEvent>()
          .toList();
      var added = await replica.merge(received);
      if (peerSums) {
        added += await _swapTwins(incoming, shared, mySums, evMsg);
      }
      var picture = false;
      if (evMsg['picture'] case final String b64) {
        try {
          picture = replica.offerPicture(base64.decode(b64));
        } on FormatException {
          // A broken picture is ignored. The icon stays until a good one.
        }
      }
      return SyncResult(sent: toSend.length, received: added, picture: picture);
    } finally {
      await incoming.cancel();
      await channel.close();
    }
  }

  /// Rounds three and four, only between phones that both send `sums`:
  /// both compare the same two lists of hashes, so both know whether they
  /// follow. Returns how many entries came in.
  Future<int> _swapTwins(
    StreamIterator<Uint8List> incoming,
    Map<String, int> shared,
    Map<String, String> mySums,
    Map<String, Object?> evMsg,
  ) async {
    // The peer compares the same two lists, the ones both sent.
    final theirs = (evMsg['sums'] as Map?) ?? const {};
    final differ = {
      for (final MapEntry(:key, :value) in shared.entries)
        if (theirs[key] != mySums[key]) key: value,
    };
    if (differ.isEmpty) return 0;
    await _sendSealed({
      't': 'ids',
      'ids': {
        for (final MapEntry(:key, :value) in differ.entries)
          key: [for (final e in replica.entriesOf(key, value)) e.id],
      },
    });
    final idsMsg = await _receiveSealed(incoming, 'ids');
    final known = <String>{
      for (final list in ((idsMsg['ids'] as Map?) ?? const {}).values)
        if (list is List) ...list.whereType<String>(),
    };
    await _sendSealed({
      't': 'twins',
      'events': [
        for (final MapEntry(:key, :value) in differ.entries)
          for (final e in replica.entriesOf(key, value))
            if (!known.contains(e.id)) e.toJson(),
      ],
    });
    final twinsMsg = await _receiveSealed(incoming, 'twins');
    return replica.merge(
      (twinsMsg['events'] as List)
          .map(GroupEvent.tryFromJson)
          .whereType<GroupEvent>(),
    );
  }

  Future<void> _sendSealed(Map<String, Object?> msg) async {
    channel.send(
      await box.seal(replica.groupKey, utf8.encode(jsonEncode(msg))),
    );
  }

  Future<Map<String, Object?>> _receiveSealed(
    StreamIterator<Uint8List> it,
    String expectedType,
  ) async {
    if (!await it.moveNext().timeout(timeout)) {
      throw const SyncException('Peer closed the connection');
    }
    final List<int> plain;
    try {
      plain = await box.open(replica.groupKey, it.current);
    } catch (_) {
      throw const SyncException('Peer does not have this group\'s key');
    }
    final msg = jsonDecode(utf8.decode(plain)) as Map<String, Object?>;
    if (msg['t'] != expectedType) {
      throw SyncException('Unexpected message ${msg['t']}');
    }
    return msg;
  }
}

/// A short hash over the ids of [entries], the same in any order.
Future<String> idSum(Iterable<GroupEvent> entries) async {
  final ids = [for (final e in entries) e.id]..sort();
  final hash = await Sha256().hash(utf8.encode(ids.join(',')));
  return toHex(hash.bytes.sublist(0, 8));
}

class SyncException implements Exception {
  const SyncException(this.message);
  final String message;
  @override
  String toString() => 'SyncException: $message';
}
