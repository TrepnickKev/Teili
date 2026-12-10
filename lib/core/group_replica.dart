import 'package:cryptography/cryptography.dart';

import 'bytes.dart';
import 'events.dart';
import 'group_state.dart';
import 'identity.dart';

/// Highest sequence number held per author.
typedef VersionVector = Map<String, int>;

/// This phone's copy of one group: the shared secret key and every event
/// received so far. Merging is a set union, so replicas converge no matter
/// in which order or how often they exchange events.
class GroupReplica {
  GroupReplica({
    required this.groupId,
    required this.groupKey,
    Iterable<GroupEvent> events = const [],
    Iterable<String> handledJoinPrompts = const [],
    Iterable<String> peerAddresses = const [],
  }) : handledJoinPrompts = {...handledJoinPrompts},
       peerAddresses = [...peerAddresses] {
    for (final e in events) {
      _insert(e);
    }
  }

  final String groupId;

  /// 32-byte key that encrypts all sync traffic for this group.
  final List<int> groupKey;

  /// Members this phone already asked "include in earlier bills?" about.
  /// Local only, never synced.
  final Set<String> handledJoinPrompts;

  /// `host:port` of members' phones this phone has synced with on the local
  /// network, most recent first. Local only, never synced.
  final List<String> peerAddresses;

  static const maxPeerAddresses = 8;

  /// Remembers [address] as the most recent peer. Returns true if it changed.
  bool rememberPeer(String address) {
    if (peerAddresses.isNotEmpty && peerAddresses.first == address) {
      return false;
    }
    peerAddresses
      ..remove(address)
      ..insert(0, address);
    if (peerAddresses.length > maxPeerAddresses) {
      peerAddresses.removeRange(maxPeerAddresses, peerAddresses.length);
    }
    return true;
  }

  final Map<String, GroupEvent> _events = {};
  final Map<String, Map<int, GroupEvent>> _byAuthor = {};
  GroupState? _state;

  /// Creates a brand-new group with [creator] as its first member.
  static Future<GroupReplica> found({
    required Identity creator,
    required String name,
    required String creatorName,
    String currency = 'EUR',
  }) async {
    final replica = GroupReplica(
      groupId: toHex(SecretKeyData.random(length: 16).bytes),
      groupKey: SecretKeyData.random(length: 32).bytes,
    );
    await replica.append(creator, EventType.groupCreated, {
      'name': name,
      'currency': currency,
      'memberName': creatorName,
    });
    return replica;
  }

  Iterable<GroupEvent> get events => _events.values;

  GroupState get state => _state ??= GroupState.fold(groupId, _events.values);

  int get maxLamport =>
      _events.values.fold(0, (m, e) => e.lamport > m ? e.lamport : m);

  VersionVector get versionVector => {
    for (final entry in _byAuthor.entries)
      entry.key: _contiguousMax(entry.value),
  };

  /// Writes a new local event authored by [me].
  Future<GroupEvent> append(
    Identity me,
    EventType type,
    Map<String, Object?> body, {
    int? minLamport,
  }) async {
    final own = _byAuthor[me.publicKeyHex] ?? const {};
    var lamport = maxLamport + 1;
    if (minLamport != null && minLamport > lamport) lamport = minLamport;
    final event = await GroupEvent.create(
      author: me,
      groupId: groupId,
      seq: _contiguousMax(own) + 1,
      lamport: lamport,
      type: type,
      body: body,
    );
    _insert(event);
    return event;
  }

  /// Verifies and adds events from a peer. Returns how many were new.
  Future<int> merge(Iterable<GroupEvent> incoming) async {
    var added = 0;
    for (final e in incoming) {
      if (e.groupId != groupId || _events.containsKey(e.id)) continue;
      if (_byAuthor[e.author]?.containsKey(e.seq) ?? false) continue;
      if (!await e.verify()) continue;
      _insert(e);
      added++;
    }
    return added;
  }

  /// Events the peer with [remote] does not have yet, oldest first per author.
  List<GroupEvent> missingFor(VersionVector remote) {
    final out = <GroupEvent>[];
    _byAuthor.forEach((author, bySeq) {
      final have = remote[author] ?? 0;
      final seqs = bySeq.keys.where((s) => s > have).toList()..sort();
      out.addAll(seqs.map((s) => bySeq[s]!));
    });
    return out;
  }

  void _insert(GroupEvent e) {
    _events[e.id] = e;
    (_byAuthor[e.author] ??= {})[e.seq] = e;
    _state = null;
  }

  static int _contiguousMax(Map<int, GroupEvent> bySeq) {
    var n = 0;
    while (bySeq.containsKey(n + 1)) {
      n++;
    }
    return n;
  }

  Map<String, Object?> toJson() => {
    'groupId': groupId,
    'key': toB64Url(groupKey),
    'events': [for (final e in _events.values) e.toJson()],
    'handledJoinPrompts': handledJoinPrompts.toList(),
    'peerAddresses': peerAddresses,
  };

  static GroupReplica fromJson(Map<String, Object?> json) => GroupReplica(
    groupId: json['groupId'] as String,
    groupKey: fromB64Url(json['key'] as String),
    events: (json['events'] as List)
        .map(GroupEvent.tryFromJson)
        .whereType<GroupEvent>(),
    handledJoinPrompts: [
      ...((json['handledJoinPrompts'] as List?) ?? const [])
          .whereType<String>(),
    ],
    peerAddresses: [
      ...((json['peerAddresses'] as List?) ?? const []).whereType<String>(),
    ],
  );
}
