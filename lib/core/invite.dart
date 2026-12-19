import 'dart:convert';

import 'bytes.dart';

/// Everything a new member needs to join. Whoever holds it can join, so it
/// should only be shown to the people being invited.
///
/// A QR code holds `teili://invite?d=<base64url json>` ([encode]), which
/// every version of Teili can scan. A link sent through a messenger is
/// `https://trepnickkev.github.io/Teili/join/#invite?d=...` ([webLink]),
/// which messengers make clickable. There the invite sits after the `#`,
/// which browsers never send to a server, so the web page only hands it on
/// to the app. Both forms can be pasted.
///
/// A hand-over code (`teili://handover?d=...`) is an invite that also
/// carries a managed member and a one-time token. Whoever scans it joins as
/// that person and takes over their bills.
class Invite {
  const Invite({
    required this.groupId,
    required this.groupName,
    required this.groupKey,
    required this.inviter,
    required this.lamport,
    this.address,
    this.relays = const [],
    this.managedId,
    this.managedName,
    this.token,
  });

  final String groupId;
  final String groupName;
  final List<int> groupKey;

  /// Inviter's public key; the joiner's MemberJoined event references it.
  final String inviter;

  /// Inviter's clock when the invite was made, so the join sorts after the
  /// inviter's own membership.
  final int lamport;

  /// Optional `host:port` where the inviter is listening for a first sync.
  final String? address;

  /// Nostr relays the group syncs through, if it opted in. Lets a remote
  /// invitee fetch the history without meeting anyone.
  final List<String> relays;

  /// For a hand-over: the managed member to take over, their name, and the
  /// token a guardian put in the group's log as a hash.
  final String? managedId;
  final String? managedName;
  final String? token;

  bool get isHandover => managedId != null && token != null;

  static const scheme = 'teili';

  /// The page an invite link opens. It passes the part after `#` on to the
  /// app, see docs/join/index.html.
  static const webBase = 'https://trepnickkev.github.io/Teili/join/';

  /// The `teili://` form, for QR codes.
  String encode() => '$scheme://${_part()}';

  /// The clickable https form, for sharing and copying.
  String webLink() => '$webBase#${_part()}';

  String _part() {
    final payload = {
      'v': 1,
      'g': groupId,
      'n': groupName,
      'k': toB64Url(groupKey),
      'i': inviter,
      'l': lamport,
      'a': ?address,
      if (relays.isNotEmpty) 'r': relays,
      'm': ?managedId,
      'mn': ?managedName,
      't': ?token,
    };
    final host = isHandover ? 'handover' : 'invite';
    return '$host?d=${toB64Url(utf8.encode(jsonEncode(payload)))}';
  }

  /// The `teili://` form of an invite link, or null for anything else. The
  /// web form must carry the invite only after the `#`, never in the path
  /// or query, which would reach the web server.
  static Uri? appUri(String text) {
    final uri = Uri.tryParse(text.trim());
    if (uri == null) return null;
    if (uri.scheme == scheme) return uri;
    final base = Uri.parse(webBase);
    if (uri.scheme != 'https' ||
        uri.host != base.host ||
        (uri.path != base.path && '${uri.path}/' != base.path) ||
        uri.hasQuery ||
        !uri.hasFragment) {
      return null;
    }
    return Uri.tryParse('$scheme://${uri.fragment}');
  }

  static Invite? tryDecode(String text) {
    try {
      final uri = appUri(text);
      if (uri == null || uri.scheme != scheme) return null;
      if (uri.host != 'invite' && uri.host != 'handover') return null;
      final m = jsonDecode(
        utf8.decode(fromB64Url(uri.queryParameters['d']!)),
      ) as Map<String, Object?>;
      if (m['v'] != 1) return null;
      final handover = uri.host == 'handover';
      final key = fromB64Url(m['k'] as String);
      if (key.length != 32) return null;
      return Invite(
        groupId: m['g'] as String,
        groupName: m['n'] as String,
        groupKey: key,
        inviter: m['i'] as String,
        lamport: m['l'] as int,
        address: m['a'] as String?,
        relays: [
          ...((m['r'] as List?) ?? const []).whereType<String>().where(
            (r) => r.startsWith('wss://'),
          ),
        ],
        managedId: handover ? m['m'] as String : null,
        managedName: handover ? m['mn'] as String? : null,
        token: handover ? m['t'] as String : null,
      );
    } catch (_) {
      return null;
    }
  }
}

/// A "sync with me" code an existing member shows: `teili://sync?g=..&a=host:port`.
class SyncOffer {
  const SyncOffer({required this.groupId, required this.address});
  final String groupId;
  final String address;

  String encode() => Uri(
    scheme: Invite.scheme,
    host: 'sync',
    queryParameters: {'g': groupId, 'a': address},
  ).toString();

  static SyncOffer? tryDecode(String text) {
    final uri = Uri.tryParse(text.trim());
    if (uri == null || uri.scheme != Invite.scheme || uri.host != 'sync') {
      return null;
    }
    final g = uri.queryParameters['g'];
    final a = uri.queryParameters['a'];
    if (g == null || a == null) return null;
    return SyncOffer(groupId: g, address: a);
  }
}
