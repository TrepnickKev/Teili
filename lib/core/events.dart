import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import 'bytes.dart';
import 'group_picture.dart' show GroupPicture;
import 'canonical_json.dart';
import 'identity.dart';

/// Kinds of change a member can make to a group. Events are immutable; the
/// group's state is always recomputed from the full set (see GroupState).
enum EventType {
  groupCreated,
  groupRenamed,
  memberJoined,
  memberRenamed,
  memberLeft,
  expenseAdded,
  expenseEdited,
  expenseDeleted,

  /// Group-wide settings, e.g. the Nostr relays used for remote sync.
  groupSettings,

  /// A member adds a person without the app, for example a child, and
  /// becomes their first guardian. Body: memberId, name.
  memberManaged,

  /// A guardian renames the person they look after. Body: memberId, name.
  managedRenamed,

  /// A guardian makes another member a guardian too. Body: memberId,
  /// guardian.
  guardianAdded,

  /// A guardian steps down (guardian is the author) or removes another
  /// guardian. Body: memberId, guardian.
  guardianRemoved,

  /// A guardian shows a hand-over code. Body: memberId and the SHA-256 of
  /// the code's one-time token.
  handoverOffered,

  /// The person now has the app and takes over their place with their own
  /// key. Body: memberId, token, name, lightningAddress.
  memberClaimed,

  /// A member adds a bill category to the group. Body: categoryId, name.
  /// Bills point at it with their "category" field.
  categoryCreated,

  /// A member renames a category, which renames it on every bill. Body:
  /// categoryId, name.
  categoryRenamed,

  /// A member removes a category, and every category with its name. Bills
  /// in it keep everything else and have no category from then on. Older
  /// versions do not know it and keep showing the category. Body:
  /// categoryId, categoryIds (all shown as one with it on the remover's
  /// phone).
  categoryRemoved,

  /// A member sets the group's icon and colour, as shown in
  /// the group list and its header. Older versions do not know it and show
  /// every group alike. Body: icon (an id from groupIcons, or none for
  /// the automatic one), color (a [GroupColor] name, or none for the
  /// automatic one), changed (the parts it changes, icon and color, or
  /// none for both). Entries of 0.6.0 have type (a [GroupType] name)
  /// instead of icon and no changed.
  groupStyled,

  /// A member set the group's background picture. Only its hash, type and
  /// size are in the log, the picture travels beside it (see
  /// [GroupPicture]). Older versions do not know it. Body: hash, mime, size.
  groupPictureSet,

  /// A member removed the group's background picture. Body: empty.
  groupPictureRemoved,
}

/// One signed entry in a group's log.
class GroupEvent {
  GroupEvent({
    required this.id,
    required this.groupId,
    required this.author,
    required this.seq,
    required this.lamport,
    required this.timestamp,
    required this.type,
    required this.body,
    required this.signature,
  });

  /// SHA-256 (hex) of the canonical unsigned content.
  final String id;
  final String groupId;

  /// Author's public key (hex).
  final String author;

  /// 1, 2, 3 ... per author per group. Lets peers say "I have up to n".
  final int seq;

  /// Lamport clock: higher than every event the author had seen.
  final int lamport;

  /// Author's wall clock (ms since epoch). Display only, never for ordering.
  final int timestamp;
  final EventType type;
  final Map<String, Object?> body;
  final String signature;

  static Map<String, Object?> _unsigned({
    required String groupId,
    required String author,
    required int seq,
    required int lamport,
    required int timestamp,
    required EventType type,
    required Map<String, Object?> body,
  }) => {
    'v': 1,
    'group': groupId,
    'author': author,
    'seq': seq,
    'lamport': lamport,
    'ts': timestamp,
    'type': type.name,
    'body': body,
  };

  static Future<String> _hash(String canonical) async {
    final h = await Sha256().hash(utf8.encode(canonical));
    return toHex(h.bytes);
  }

  static Future<GroupEvent> create({
    required Identity author,
    required String groupId,
    required int seq,
    required int lamport,
    required EventType type,
    required Map<String, Object?> body,
    int? timestamp,
  }) async {
    final ts = timestamp ?? DateTime.now().millisecondsSinceEpoch;
    final canonical = canonicalJson(
      _unsigned(
        groupId: groupId,
        author: author.publicKeyHex,
        seq: seq,
        lamport: lamport,
        timestamp: ts,
        type: type,
        body: body,
      ),
    );
    return GroupEvent(
      id: await _hash(canonical),
      groupId: groupId,
      author: author.publicKeyHex,
      seq: seq,
      lamport: lamport,
      timestamp: ts,
      type: type,
      body: body,
      signature: await author.sign(utf8.encode(canonical)),
    );
  }

  /// True when the id matches the content and the author's signature holds.
  Future<bool> verify() async {
    final canonical = canonicalJson(
      _unsigned(
        groupId: groupId,
        author: author,
        seq: seq,
        lamport: lamport,
        timestamp: timestamp,
        type: type,
        body: body,
      ),
    );
    if (await _hash(canonical) != id) return false;
    return Identity.verify(
      utf8.encode(canonical),
      signatureHex: signature,
      publicKeyHex: author,
    );
  }

  /// Total order used to fold the log. Same on every phone.
  static int compare(GroupEvent a, GroupEvent b) {
    final l = a.lamport.compareTo(b.lamport);
    if (l != 0) return l;
    final au = a.author.compareTo(b.author);
    if (au != 0) return au;
    return a.id.compareTo(b.id);
  }

  Map<String, Object?> toJson() => {
    ..._unsigned(
      groupId: groupId,
      author: author,
      seq: seq,
      lamport: lamport,
      timestamp: timestamp,
      type: type,
      body: body,
    ),
    'id': id,
    'sig': signature,
  };

  /// Parses an event; returns null for anything malformed or of an unknown
  /// type (e.g. written by a newer app version), which is then ignored.
  static GroupEvent? tryFromJson(Object? json) {
    try {
      final m = json as Map<String, Object?>;
      if (m['v'] != 1) return null;
      final type = EventType.values.asNameMap()[m['type']];
      if (type == null) return null;
      return GroupEvent(
        id: m['id'] as String,
        groupId: m['group'] as String,
        author: m['author'] as String,
        seq: m['seq'] as int,
        lamport: m['lamport'] as int,
        timestamp: m['ts'] as int,
        type: type,
        body: Map<String, Object?>.from(m['body'] as Map),
        signature: m['sig'] as String,
      );
    } catch (_) {
      return null;
    }
  }
}
