import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'bytes.dart';
import 'crypto_box.dart';

/// Everything a member needs to carry over to a new phone: the identity
/// seed, the name, and the keys of their groups. The bills themselves are
/// not in it; they come back from the other members and the relays.
class IdentityMove {
  IdentityMove({
    required this.seed,
    required this.name,
    required this.groups,
    this.lightningAddress,
  });

  final List<int> seed;
  final String name;

  /// Where others pay this member back. Codes made before it was carried
  /// have none.
  final String? lightningAddress;
  final List<MovedGroup> groups;

  Map<String, Object?> toJson() => {
    'v': 1,
    'seed': toB64Url(seed),
    'name': name,
    'ln': ?lightningAddress,
    'groups': [for (final g in groups) g.toJson()],
  };

  static IdentityMove fromJson(Map<String, Object?> json) {
    if (json['v'] != 1) throw const MoveCodeException();
    final seed = fromB64Url(json['seed'] as String);
    if (seed.length != 32) throw const MoveCodeException();
    return IdentityMove(
      seed: seed,
      name: json['name'] as String? ?? '',
      lightningAddress: json['ln'] as String?,
      groups: [
        for (final g in (json['groups'] as List? ?? const []))
          MovedGroup.fromJson((g as Map).cast()),
      ],
    );
  }
}

/// A group as the new phone needs it to start syncing.
class MovedGroup {
  MovedGroup({
    required this.groupId,
    required this.groupKey,
    this.relays = const [],
    this.peerAddresses = const [],
    this.handledJoinPrompts = const [],
  });

  final String groupId;
  final List<int> groupKey;
  final List<String> relays;
  final List<String> peerAddresses;
  final List<String> handledJoinPrompts;

  Map<String, Object?> toJson() => {
    'id': groupId,
    'key': toB64Url(groupKey),
    if (relays.isNotEmpty) 'relays': relays,
    if (peerAddresses.isNotEmpty) 'peers': peerAddresses,
    if (handledJoinPrompts.isNotEmpty) 'asked': handledJoinPrompts,
  };

  static MovedGroup fromJson(Map<String, Object?> json) {
    List<String> strings(Object? v) => [
      ...((v as List?) ?? const []).whereType<String>(),
    ];
    final key = fromB64Url(json['key'] as String);
    if (key.length != 32) throw const MoveCodeException();
    return MovedGroup(
      groupId: json['id'] as String,
      groupKey: key,
      relays: strings(json['relays']),
      peerAddresses: strings(json['peers']),
      handledJoinPrompts: strings(json['asked']),
    );
  }
}

/// The code is wrong, damaged, or the passphrase does not fit.
class MoveCodeException implements Exception {
  const MoveCodeException();

  @override
  String toString() => 'Wrong passphrase or damaged code';
}

const movePrefix = 'tabkin-move:';

/// PBKDF2 rounds for new codes. The count travels in the code, so it can be
/// raised later without breaking older codes.
const defaultMoveRounds = 300000;

const _version = 1;

/// Codes made without a passphrase. Their key comes from a fixed app
/// constant and the salt, so the code alone is enough to open them.
const _versionOpen = 2;
const _openKeyLabel = 'tabkin-move-without-passphrase:';
const _minRounds = 1000;
const _maxRounds = 10000000;
const minPassphraseLength = 8;

bool looksLikeMoveCode(String text) {
  final t = text.trim();
  return t.startsWith(movePrefix) && t.length > movePrefix.length + 40;
}

/// Encrypts [move] with a key derived from [passphrase]. Layout after the
/// prefix, base64url: version 1 | rounds (4 bytes) | salt (16) | sealed.
/// With an empty [passphrase] the layout is version 2 | salt (16) | sealed,
/// and the key comes from a fixed app constant: anyone with the code can
/// open it. The sealed part is the compressed JSON, so the QR code stays
/// small.
Future<String> sealMove(
  IdentityMove move,
  String passphrase, {
  int rounds = defaultMoveRounds,
}) async {
  final salt = SecretKeyData.random(length: 16).bytes;
  final plain = zlib.encode(utf8.encode(jsonEncode(move.toJson())));
  if (passphrase.isEmpty) {
    final sealed = await seal(await _openKey(salt), plain);
    return movePrefix + toB64Url([_versionOpen, ...salt, ...sealed]);
  }
  final key = await _deriveKey(passphrase, salt, rounds);
  final sealed = await seal(key, plain);
  final header = ByteData(5)
    ..setUint8(0, _version)
    ..setUint32(1, rounds);
  return movePrefix +
      toB64Url([...header.buffer.asUint8List(), ...salt, ...sealed]);
}

/// Whether [code] was made with a passphrase, so the user must be asked for
/// it. True for anything that cannot be read, so that [openMove] reports it.
bool moveNeedsPassphrase(String code) {
  final t = code.trim();
  if (!looksLikeMoveCode(t)) return true;
  try {
    final raw = fromB64Url(t.substring(movePrefix.length));
    return raw.isEmpty || raw[0] != _versionOpen;
  } catch (_) {
    return true;
  }
}

/// Reverses [sealMove]. Codes made without a passphrase ignore
/// [passphrase]. Throws [MoveCodeException] for a wrong passphrase or a
/// damaged code.
Future<IdentityMove> openMove(String code, [String passphrase = '']) async {
  final t = code.trim();
  if (!looksLikeMoveCode(t)) throw const MoveCodeException();
  final Uint8List raw;
  try {
    raw = fromB64Url(t.substring(movePrefix.length));
  } catch (_) {
    throw const MoveCodeException();
  }
  final List<int> key;
  final Uint8List sealed;
  if (raw.length > 16 + 40 && raw[0] == _versionOpen) {
    final salt = raw.sublist(1, 17);
    key = await _openKey(salt);
    sealed = raw.sublist(17);
  } else {
    if (raw.length < 5 + 16 + 40 || raw[0] != _version) {
      throw const MoveCodeException();
    }
    final rounds = ByteData.sublistView(raw, 1, 5).getUint32(0);
    if (rounds < _minRounds || rounds > _maxRounds) {
      throw const MoveCodeException();
    }
    final salt = raw.sublist(5, 21);
    key = await _deriveKey(passphrase, salt, rounds);
    sealed = raw.sublist(21);
  }
  try {
    final plain = await open(key, sealed);
    final json = jsonDecode(utf8.decode(zlib.decode(plain)));
    return IdentityMove.fromJson((json as Map).cast());
  } on MoveCodeException {
    rethrow;
  } catch (_) {
    throw const MoveCodeException();
  }
}

/// The key of a code without a passphrase: SHA-256 of a fixed label and the
/// salt. It only keeps the code from being plain text.
Future<List<int>> _openKey(List<int> salt) async {
  final hash = await Sha256().hash([...utf8.encode(_openKeyLabel), ...salt]);
  return hash.bytes;
}

/// PBKDF2-HMAC-SHA256, run on a second isolate so the screen keeps moving
/// while it works.
Future<List<int>> _deriveKey(String passphrase, List<int> salt, int rounds) =>
    Isolate.run(() async {
      final kdf = Pbkdf2(
        macAlgorithm: Hmac.sha256(),
        iterations: rounds,
        bits: 256,
      );
      final key = await kdf.deriveKeyFromPassword(
        password: passphrase,
        nonce: salt,
      );
      return key.extractBytes();
    });
