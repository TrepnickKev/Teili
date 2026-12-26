import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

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
class SyncSession {
  SyncSession(
    this.channel,
    this.replica, {
    this.timeout = const Duration(seconds: 20),
  });

  final FrameChannel channel;
  final GroupReplica replica;
  final Duration timeout;

  Future<SyncResult> run() async {
    final incoming = StreamIterator(channel.frames);
    try {
      final mine = replica.picture;
      final myHash = mine == null ? null : replica.state.picture!.hash;
      await _sendSealed({
        't': 'vv',
        'vv': replica.versionVector,
        'picture': ?myHash,
      });
      final vvMsg = await _receiveSealed(incoming, 'vv');
      final remoteVv = Map<String, int>.from(vvMsg['vv'] as Map);

      final toSend = replica.missingFor(remoteVv);
      await _sendSealed({
        't': 'events',
        'events': [for (final e in toSend) e.toJson()],
        // After the events, so a peer that only wants those reads them first.
        if (mine != null && vvMsg['picture'] != myHash)
          'picture': base64.encode(mine),
      });
      final evMsg = await _receiveSealed(incoming, 'events');
      final received = (evMsg['events'] as List)
          .map(GroupEvent.tryFromJson)
          .whereType<GroupEvent>()
          .toList();
      final added = await replica.merge(received);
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

class SyncException implements Exception {
  const SyncException(this.message);
  final String message;
  @override
  String toString() => 'SyncException: $message';
}
