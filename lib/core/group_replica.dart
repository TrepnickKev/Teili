import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import 'bytes.dart';
import 'events.dart';
import 'group_picture.dart';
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
    Iterable<String> bootstrapRelays = const [],
    int? lastActivity,
    int? heldSince,
    Uint8List? pictureBytes,
    Map<String, PictureOnRelay> pictureOnRelays = const {},
    this.catchingUpSince,
    this.catchUpAnchor,
    this.catchUpOwnSeq = 0,
    this.lightningPending = false,
  }) : // The parameter keeps a public name for callers.
       // ignore: prefer_initializing_formals
       _pictureBytes = pictureBytes,
       pictureOnRelays = {...pictureOnRelays},
       handledJoinPrompts = {...handledJoinPrompts},
       peerAddresses = [...peerAddresses],
       bootstrapRelays = List.unmodifiable(bootstrapRelays) {
    for (final e in events) {
      _insert(e);
    }
    // A new, joined or restored group is held from now on. A copy saved
    // before heldSince existed treats every entry as news, as it did.
    this.heldSince = heldSince ?? (_events.isEmpty ? now() : 0);
    // A new or just joined group counts from now.
    this.lastActivity =
        lastActivity ?? (_events.isEmpty ? now() : _latestTimestamp());
  }

  /// When this copy came back from a backup file and still waits, or null.
  /// The phone that made the backup may have written more entries after
  /// it, so this phone writes nothing of its own until it has caught up.
  /// Otherwise it would number new entries like ones the others already
  /// hold. The wait ends once it synced with a member's phone directly, or
  /// a relay showed it holds everything written since the backup (see
  /// [relayCoversBackup]), or the person chose to write anyway (see
  /// [mayWriteAnyway]). Local only.
  int? catchingUpSince;

  bool get catchingUp => catchingUpSince != null;

  /// The id of the newest entry the backup held. A relay that still has it
  /// also keeps everything written after it, as it drops entries only by
  /// age. Local only.
  String? catchUpAnchor;

  /// How many entries of this member the backup held. One with a higher
  /// number on a relay was written after the backup. Local only.
  int catchUpOwnSeq;

  /// The Lightning address was changed on this phone while the group was
  /// catching up, so it goes out afterwards. Local only.
  bool lightningPending;

  /// How long a restored group waits before Write anyway is offered.
  static const writeAnywayAfter = Duration(minutes: 30);

  /// Whether the person may end the wait themselves, see [writeAnywayAfter].
  bool get mayWriteAnyway =>
      catchingUp && now() - catchingUpSince! >= writeAnywayAfter.inMilliseconds;

  /// Starts the wait after a restore for member [me], see [catchingUp].
  void startCatchUp(String me) {
    catchingUpSince = now();
    GroupEvent? newest;
    for (final e in _events.values) {
      if (newest == null || GroupEvent.compare(e, newest) > 0) newest = e;
    }
    catchUpAnchor = newest?.id;
    catchUpOwnSeq = versionVector[me] ?? 0;
  }

  /// Ends the wait, see [catchingUp].
  void endCatchUp() {
    catchingUpSince = null;
    lightningPending = false;
    catchUpAnchor = null;
    catchUpOwnSeq = 0;
  }

  /// Whether a relay that holds the entries [onRelay] has everything
  /// written since the backup: it still has the newest entry of the backup,
  /// or an entry of [me] written after it. An empty relay or one that
  /// dropped the backup's entries proves nothing.
  bool relayCoversBackup(Set<String> onRelay, String me) {
    if (catchUpAnchor case final anchor? when onRelay.contains(anchor)) {
      return true;
    }
    final mine = _byAuthor[me] ?? const {};
    return mine.entries.any(
      (e) =>
          e.key > catchUpOwnSeq && e.value.any((x) => onRelay.contains(x.id)),
    );
  }

  /// When this phone first held the group, by its own clock. Entries that
  /// arrive later but were written before it are history, as when the
  /// group moves to a new phone in several parts, and count from their own
  /// time instead of from when they arrive. Local only, never synced.
  late final int heldSince;

  /// Clock for [lastActivity], replaceable in tests.
  static int Function() now = () => DateTime.now().millisecondsSinceEpoch;

  /// When this phone last wrote or received a relevant event of the group
  /// (see [isRelevant]), in milliseconds since 1970. The groups are listed
  /// by it, newest first.
  /// Taken from this phone's own clock, so a member whose clock is wrong
  /// cannot move a group to the top on other phones. Local only, never
  /// synced.
  late int lastActivity;

  /// Whether an event of [type] moves the group to the top of the list:
  /// bills and payments added, edited or deleted, the group created, and
  /// people joining, added, taking over their place or leaving. Its look,
  /// name, categories, members' names, guardians and settings do not.
  static bool isRelevant(EventType type) => switch (type) {
    EventType.groupCreated ||
    EventType.memberJoined ||
    EventType.memberManaged ||
    EventType.memberClaimed ||
    EventType.memberLeft ||
    EventType.expenseAdded ||
    EventType.expenseEdited ||
    EventType.expenseDeleted => true,
    EventType.groupRenamed ||
    EventType.memberRenamed ||
    EventType.groupSettings ||
    EventType.managedRenamed ||
    EventType.guardianAdded ||
    EventType.guardianRemoved ||
    EventType.handoverOffered ||
    EventType.categoryCreated ||
    EventType.categoryRenamed ||
    EventType.categoryRemoved ||
    EventType.groupStyled ||
    EventType.groupPictureSet ||
    EventType.groupPictureRemoved => false,
  };

  // For a copy saved before lastActivity existed, the newest time a
  // relevant event claims, but never later than now.
  int _latestTimestamp() {
    final latest = _events.values.fold(
      0,
      (m, e) => isRelevant(e.type) && e.timestamp > m ? e.timestamp : m,
    );
    final n = now();
    return latest > n ? n : latest;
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

  /// Relays to fetch the history from while this copy holds none of it yet,
  /// for example right after moving to a new phone. Local only, never synced.
  final List<String> bootstrapRelays;

  /// The relays to sync with: the group's own setting once its history is
  /// here, [bootstrapRelays] until then.
  List<String> get relays => state.relaysKnown || bootstrapRelays.isEmpty
      ? state.nostrRelays
      : bootstrapRelays;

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

  Uint8List? _pictureBytes;
  String? _pictureBytesHash;

  /// The group's background picture, once its bytes are on this phone and
  /// match the hash in the log. Null while there is none or it has not
  /// arrived yet. Stays the same object until the picture changes, so the
  /// image cache keeps it.
  Uint8List? get picture {
    final want = state.picture;
    final bytes = _pictureBytes;
    if (want == null || bytes == null) return null;
    _pictureBytesHash ??= pictureHash(bytes);
    return _pictureBytesHash == want.hash ? bytes : null;
  }

  /// True if the log names a picture whose bytes are not here yet.
  bool get pictureMissing => state.picture != null && picture == null;

  /// What this phone knows about the picture on each relay, keyed by relay
  /// address. Each record names its picture, so one for an older picture
  /// never holds back a newer one. Local only, never synced.
  final Map<String, PictureOnRelay> pictureOnRelays;

  /// Keeps [bytes] if they are the picture the log asks for. Returns true if
  /// that filled a missing picture.
  bool offerPicture(Uint8List bytes) {
    final want = state.picture;
    if (want == null || picture != null) return false;
    if (bytes.length > maxPictureBytes || pictureHash(bytes) != want.hash) {
      return false;
    }
    _keepPicture(bytes);
    return true;
  }

  /// Sets a new picture for everyone, written by [me]. Returns the event.
  Future<GroupEvent> setPicture(
    Identity me,
    Uint8List bytes, {
    String mime = 'image/jpeg',
  }) {
    if (bytes.isEmpty || bytes.length > maxPictureBytes) {
      throw ArgumentError('Picture of ${bytes.length} bytes');
    }
    _keepPicture(bytes);
    return append(
      me,
      EventType.groupPictureSet,
      GroupPicture(
        hash: _pictureBytesHash!,
        mime: mime,
        size: bytes.length,
      ).toBody(),
    );
  }

  void _keepPicture(Uint8List bytes) {
    _pictureBytes = bytes;
    _pictureBytesHash = pictureHash(bytes);
  }

  final Map<String, GroupEvent> _events = {};

  /// The entries per author and number, ordered by id. Usually one, more
  /// when two phones wrote as the same member with the same number, see
  /// [maxPerNumber].
  final Map<String, Map<int, List<GroupEvent>>> _byAuthor = {};

  /// How many different entries of one author with the same number are
  /// kept. Two phones as one member, a restore from an old backup or a
  /// group joined again each add one. Of more, every phone keeps the ones
  /// with the lowest ids, so all of them keep the same and a member cannot
  /// fill up the others' phones.
  static const maxPerNumber = 4;
  GroupState? _state;

  /// Creates a brand-new group with [creator] as its first member.
  static Future<GroupReplica> found({
    required Identity creator,
    required String name,
    required String creatorName,
    String currency = 'EUR',
    String? lightningAddress,
    String? icon,
    GroupColor? color,
  }) async {
    final replica = GroupReplica(
      groupId: toHex(SecretKeyData.random(length: 16).bytes),
      groupKey: SecretKeyData.random(length: 32).bytes,
    );
    await replica.append(creator, EventType.groupCreated, {
      'name': name,
      'currency': currency,
      'memberName': creatorName,
      'lightningAddress': ?lightningAddress,
      // None for the automatic ones. Version 0.6.0 knows no icons and
      // shows such a group as of the kind Other.
      'icon': ?icon,
      'color': ?color?.name,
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

  Future<void> _appending = Future.value();

  /// Writes a new local event authored by [me]. Calls run one after the
  /// other, so two quick appends never get the same sequence number.
  Future<GroupEvent> append(
    Identity me,
    EventType type,
    Map<String, Object?> body, {
    int? minLamport,
  }) {
    final next = _appending.then(
      (_) => _append(me, type, body, minLamport: minLamport),
    );
    _appending = next.then((_) {}, onError: (Object _) {});
    return next;
  }

  Future<GroupEvent> _append(
    Identity me,
    EventType type,
    Map<String, Object?> body, {
    int? minLamport,
  }) async {
    if (catchingUp) throw const CatchingUpException();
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
    // A merge during the signing above may have filled this slot with an
    // older event of ours that the others already hold: take the next one.
    if (_byAuthor[me.publicKeyHex]?.containsKey(event.seq) ?? false) {
      return _append(me, type, body, minLamport: minLamport);
    }
    _insert(event);
    if (isRelevant(type)) lastActivity = now();
    return event;
  }

  /// Members who wrote an entry with a number this copy already held
  /// with another entry, while this phone held the group. For this phone's
  /// own member that means another phone writes as it too. Entries from
  /// before, as after deleting the group and joining it again, are this
  /// phone's own older ones and count not.
  final Set<String> _twinsFrom = {};

  /// Behaves like version 0.6.1 and older, which keep only the first entry
  /// of an author with a number. For tests.
  @visibleForTesting
  bool keepsFirstOnly = false;

  /// Whether [author] wrote such an entry since the last call, see
  /// [_twinsFrom].
  bool takeTwinsFrom(String author) => _twinsFrom.remove(author);

  /// Verifies and adds events from a peer. Returns how many were new. An
  /// entry with a number its author already used for another entry is kept
  /// as well, so that every phone ends up with the same entries whatever
  /// order they arrive in.
  Future<int> merge(Iterable<GroupEvent> incoming) async {
    var added = 0;
    for (final e in incoming) {
      if (e.groupId != groupId || _events.containsKey(e.id)) continue;
      if (_isOutranked(e)) continue;
      final twin = _byAuthor[e.author]?[e.seq]?.isNotEmpty ?? false;
      if (twin && keepsFirstOnly) continue;
      if (!await e.verify()) continue;
      if (!_insert(e)) continue;
      added++;
      if (twin && e.timestamp >= heldSince) _twinsFrom.add(e.author);
      if (!isRelevant(e.type)) continue;
      // History written before this phone held the group, which a move to
      // a new phone or a join brings in parts, counts from its own time,
      // never later than now. Anything else is news and counts from now,
      // so a member with a wrong clock moves nothing.
      final n = now();
      final at = e.timestamp < heldSince
          ? (e.timestamp > n ? n : e.timestamp)
          : n;
      if (at > lastActivity) lastActivity = at;
    }
    return added;
  }

  /// Whether [e] would not be kept, as [maxPerNumber] entries with lower
  /// ids hold its number already. Saves checking its signature.
  bool _isOutranked(GroupEvent e) {
    final slot = _byAuthor[e.author]?[e.seq];
    return slot != null &&
        slot.length >= maxPerNumber &&
        slot.last.id.compareTo(e.id) < 0;
  }

  /// Events the peer with [remote] does not have yet, oldest first per author.
  List<GroupEvent> missingFor(VersionVector remote) {
    final out = <GroupEvent>[];
    _byAuthor.forEach((author, bySeq) {
      final have = remote[author] ?? 0;
      final seqs = bySeq.keys.where((s) => s > have).toList()..sort();
      for (final s in seqs) {
        out.addAll(bySeq[s]!);
      }
    });
    return out;
  }

  /// The entries of [author] up to number [upTo], twins included.
  Iterable<GroupEvent> entriesOf(String author, int upTo) sync* {
    final bySeq = _byAuthor[author];
    if (bySeq == null) return;
    for (final MapEntry(:key, :value) in bySeq.entries) {
      if (key <= upTo) yield* value;
    }
  }

  /// Adds [e], also next to other entries of its author with the same
  /// number. Of more than [maxPerNumber] there, the one with the highest id
  /// goes. Returns whether [e] was kept.
  bool _insert(GroupEvent e) {
    final slot = (_byAuthor[e.author] ??= {})[e.seq] ??= [];
    var at = slot.length;
    while (at > 0 && slot[at - 1].id.compareTo(e.id) > 0) {
      at--;
    }
    slot.insert(at, e);
    _events[e.id] = e;
    _state = null;
    if (slot.length > maxPerNumber) {
      final out = slot.removeLast();
      _events.remove(out.id);
      return out.id != e.id;
    }
    return true;
  }

  static int _contiguousMax(Map<int, List<GroupEvent>> bySeq) {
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
    if (bootstrapRelays.isNotEmpty) 'bootstrapRelays': bootstrapRelays,
    'lastActivity': lastActivity,
    'heldSince': heldSince,
    'catchingUpSince': ?catchingUpSince,
    'catchUpAnchor': ?catchUpAnchor,
    if (catchUpOwnSeq > 0) 'catchUpOwnSeq': catchUpOwnSeq,
    if (lightningPending) 'lightningPending': true,
    // Only the picture the log asks for is kept, an old one is dropped.
    if (picture case final bytes?) 'picture': base64.encode(bytes),
    if (picture != null && pictureOnRelays.isNotEmpty)
      'pictureOnRelays': {
        for (final MapEntry(:key, :value) in pictureOnRelays.entries)
          key: value.toJson(),
      },
  };

  /// The group for a backup file: the key, every entry, the picture and
  /// what this member already answered. What only fits this phone stays
  /// out, such as when it got the group and what it knows about relays.
  Map<String, Object?> toBackupJson() => {
    'groupId': groupId,
    'key': toB64Url(groupKey),
    'events': [for (final e in _events.values) e.toJson()],
    'handledJoinPrompts': handledJoinPrompts.toList(),
    'peerAddresses': peerAddresses,
    if (bootstrapRelays.isNotEmpty) 'bootstrapRelays': bootstrapRelays,
    'lastActivity': lastActivity,
    if (picture case final bytes?) 'picture': base64.encode(bytes),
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
    bootstrapRelays: [
      ...((json['bootstrapRelays'] as List?) ?? const []).whereType<String>(),
    ],
    lastActivity: (json['lastActivity'] as num?)?.toInt(),
    heldSince: (json['heldSince'] as num?)?.toInt(),
    catchingUpSince: (json['catchingUpSince'] as num?)?.toInt(),
    catchUpAnchor: json['catchUpAnchor'] as String?,
    catchUpOwnSeq: (json['catchUpOwnSeq'] as num?)?.toInt() ?? 0,
    lightningPending: json['lightningPending'] == true,
    pictureBytes: switch (json['picture']) {
      final String b64 => base64.decode(b64),
      _ => null,
    },
    pictureOnRelays: {
      for (final MapEntry(:key, :value)
          in ((json['pictureOnRelays'] as Map?) ?? const {}).entries)
        if (key is String) key: ?PictureOnRelay.fromJson(value),
    },
  );
}

/// This copy came back from a backup and has not caught up yet, see
/// [GroupReplica.catchingUp].
class CatchingUpException implements Exception {
  const CatchingUpException();

  @override
  String toString() => 'The group is still catching up after a restore';
}
