import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../core/crypto_box.dart' as box;
import '../core/events.dart';
import '../core/group_replica.dart';
import 'frame_channel.dart';

class SyncResult {
  const SyncResult({required this.sent, required this.received});
  final int sent;

  /// New, valid events merged into the local replica.
  final int received;

  @override
  String toString() => 'SyncResult(sent: $sent, received: $received)';
}

/// One anti-entropy round between two replicas of the same group:
/// 1. both send their version vector,
/// 2. both send the events the other is missing,
/// 3. both merge what they received.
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
      await _sendSealed({'t': 'vv', 'vv': replica.versionVector});
      final vvMsg = await _receiveSealed(incoming, 'vv');
      final remoteVv = Map<String, int>.from(vvMsg['vv'] as Map);

      final toSend = replica.missingFor(remoteVv);
      await _sendSealed({
        't': 'events',
        'events': [for (final e in toSend) e.toJson()],
      });
      final evMsg = await _receiveSealed(incoming, 'events');
      final received = (evMsg['events'] as List)
          .map(GroupEvent.tryFromJson)
          .whereType<GroupEvent>()
          .toList();
      final added = await replica.merge(received);
      return SyncResult(sent: toSend.length, received: added);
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
