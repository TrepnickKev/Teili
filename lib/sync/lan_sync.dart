import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../core/bytes.dart';
import '../core/group_replica.dart';
import 'frame_channel.dart';
import 'sync_session.dart';

/// Sync over TCP between phones on the same network. No server is involved:
/// one phone listens, the other connects to the address shown in its QR code.
class _SocketChannel implements FrameChannel {
  _SocketChannel(this._socket, this.frames);
  final Socket _socket;

  @override
  final Stream<Uint8List> frames;

  @override
  void send(List<int> frame) => _socket.add(lengthPrefixed(frame));

  @override
  Future<void> close() async {
    try {
      await _socket.flush();
    } catch (_) {}
    await _socket.close();
  }
}

/// Splits the frame stream into the first frame and the rest, so the hello
/// can be read before handing the channel to [SyncSession].
Future<(Uint8List, Stream<Uint8List>)?> _readHello(Socket socket) async {
  final controller = StreamController<Uint8List>();
  final first = Completer<Uint8List?>();
  late StreamSubscription<Uint8List> sub;
  sub = socket
      .transform(const LengthPrefixedDecoder())
      .listen(
        (frame) {
          if (!first.isCompleted) {
            first.complete(frame);
          } else {
            controller.add(frame);
          }
        },
        onError: (Object e) {
          if (!first.isCompleted) first.complete(null);
          controller.addError(e);
        },
        onDone: () {
          if (!first.isCompleted) first.complete(null);
          controller.close();
        },
        cancelOnError: true,
      );
  controller.onCancel = () => sub.cancel();
  final hello = await first.future.timeout(
    const Duration(seconds: 10),
    onTimeout: () => null,
  );
  if (hello == null) {
    await sub.cancel();
    return null;
  }
  return (hello, controller.stream);
}

class LanSyncServer {
  LanSyncServer._(this._server, this._lookup, this._onSynced);

  final ServerSocket _server;
  final Future<GroupReplica?> Function(String groupId) _lookup;
  final void Function(
    GroupReplica replica,
    SyncResult result,
    String? peerAddress,
  )?
  _onSynced;

  int get port => _server.port;

  /// Listens on all interfaces. [lookup] returns the replica whose
  /// [lanTagFor] is the given tag, or null to refuse.
  static Future<LanSyncServer> start({
    required Future<GroupReplica?> Function(String groupId) lookup,
    void Function(GroupReplica replica, SyncResult result, String? peerAddress)?
    onSynced,
    int port = 0,
  }) async {
    ServerSocket server;
    try {
      server = await ServerSocket.bind(InternetAddress.anyIPv4, port);
    } on SocketException {
      // Preferred port taken (e.g. a second app instance): any free port.
      server = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
    }
    final s = LanSyncServer._(server, lookup, onSynced);
    server.listen(s._handle);
    return s;
  }

  Future<void> _handle(Socket socket) async {
    try {
      final hello = await _readHello(socket);
      if (hello == null) return socket.destroy();
      final msg = jsonDecode(utf8.decode(hello.$1)) as Map<String, Object?>;
      final replica = await _lookup(msg['tag'] as String? ?? '');
      if (replica == null) return socket.destroy();
      // Where the peer itself listens: its IP as seen here plus the port it
      // announced, so this phone can sync back later without a QR code.
      final listenPort = msg['listen'];
      final peerAddress = listenPort is int
          ? '${socket.remoteAddress.address}:$listenPort'
          : null;
      final result = await SyncSession(
        _SocketChannel(socket, hello.$2),
        replica,
      ).run();
      _onSynced?.call(replica, result, peerAddress);
    } catch (_) {
      socket.destroy();
    }
  }

  Future<void> stop() => _server.close();
}

/// Connects to a listening phone at [host]:[port] and syncs [replica].
/// [listenPort] is this phone's own listening port, announced so the other
/// phone can connect back later.
Future<SyncResult> lanSync(
  String host,
  int port,
  GroupReplica replica, {
  int? listenPort,
  Duration connectTimeout = const Duration(seconds: 10),
}) async {
  final socket = await Socket.connect(host, port, timeout: connectTimeout);
  socket.add(
    lengthPrefixed(
      utf8.encode(
        jsonEncode({
          'hello': 2,
          'tag': await lanTagFor(replica.groupKey),
          'listen': ?listenPort,
        }),
      ),
    ),
  );
  final channel = _SocketChannel(
    socket,
    socket.transform(const LengthPrefixedDecoder()),
  );
  return SyncSession(channel, replica).run();
}

/// Parses "host:port".
(String, int)? parseAddress(String address) {
  final i = address.lastIndexOf(':');
  if (i <= 0) return null;
  final port = int.tryParse(address.substring(i + 1));
  if (port == null) return null;
  return (address.substring(0, i), port);
}

/// Names the group in the unencrypted hello without revealing its id:
/// only holders of the group key can compute it.
Future<String> lanTagFor(List<int> groupKey) async {
  final h = await Sha256().hash([...utf8.encode('tabkin-lan-v1'), ...groupKey]);
  return toHex(h.bytes);
}

/// Best guess at this phone's address on the local network: Wi-Fi or
/// Ethernet with a private address first, mobile data last.
Future<String?> localIpv4() async {
  final interfaces = await NetworkInterface.list(
    type: InternetAddressType.IPv4,
  );
  String? best;
  var bestScore = -1000;
  for (final i in interfaces) {
    for (final a in i.addresses) {
      if (a.isLoopback || a.isLinkLocal) continue;
      final score = addressScore(i.name, a.address);
      if (score > bestScore) {
        best = a.address;
        bestScore = score;
      }
    }
  }
  return best;
}

/// How likely [address] on interface [name] is reachable by phones on the
/// same Wi-Fi. Higher is better.
int addressScore(String name, String address) {
  final n = name.toLowerCase();
  var score = 0;
  if (RegExp(r'^(wlan|wlp|wifi|en|eth|ap|swlan)').hasMatch(n)) score += 2;
  if (RegExp(r'^(rmnet|ccmni|pdp|wwan|v4-rmnet|clat|tun|ppp)').hasMatch(n)) {
    score -= 2;
  }
  final p = address.split('.').map(int.tryParse).toList();
  if (p.length == 4 && p.every((x) => x != null)) {
    final isPrivate =
        p[0] == 192 && p[1] == 168 ||
        p[0] == 10 ||
        p[0] == 172 && p[1]! >= 16 && p[1]! < 32;
    if (isPrivate) score += 1;
  }
  return score;
}
