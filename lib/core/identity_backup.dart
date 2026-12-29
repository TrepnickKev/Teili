import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'bytes.dart';
import 'identity.dart';

/// Everything needed to continue as this member on a new phone when the
/// old one is gone: the identity, the name, the groups with their whole
/// signed history and pictures, and the favorites and the sort order.
/// Unlike a move code it needs no other phone and no relay to bring the
/// bills back.
class IdentityBackup {
  IdentityBackup({
    required this.seed,
    required this.name,
    required this.groups,
    required this.createdAt,
    this.lightningAddress,
    this.favorites = const {},
    this.groupOrder,
  });

  final List<int> seed;
  final String name;
  final String? lightningAddress;

  /// Each group as GroupReplica.toBackupJson() wrote it.
  final List<Map<String, Object?>> groups;

  /// When the backup was made, in milliseconds since 1970.
  final int createdAt;
  final Set<String> favorites;

  /// How the groups were sorted, null for the latest change first.
  final String? groupOrder;

  Map<String, Object?> toJson() => {
    'v': backupContentVersion,
    'created': createdAt,
    'seed': toB64Url(seed),
    'name': name,
    'ln': ?lightningAddress,
    'groups': groups,
    if (favorites.isNotEmpty) 'favorites': favorites.toList()..sort(),
    'order': ?groupOrder,
  };

  static IdentityBackup fromJson(Map<String, Object?> json) {
    final v = json['v'];
    if (v is! int) throw const BackupException(BackupProblem.damaged);
    if (v > backupContentVersion) {
      throw const BackupException(BackupProblem.newer);
    }
    final seed = fromB64Url(json['seed'] as String);
    if (seed.length != 32) throw const BackupException(BackupProblem.damaged);
    return IdentityBackup(
      seed: seed,
      name: json['name'] as String? ?? '',
      lightningAddress: json['ln'] as String?,
      createdAt: (json['created'] as num).toInt(),
      groups: [
        for (final g in (json['groups'] as List? ?? const []))
          (g as Map).cast<String, Object?>(),
      ],
      favorites: {
        ...((json['favorites'] as List?) ?? const []).whereType<String>(),
      },
      groupOrder: json['order'] as String?,
    );
  }
}

/// The member id of the person in [backup], for their avatar.
Future<String> backupMemberId(IdentityBackup backup) async =>
    (await Identity.fromSeed(backup.seed)).publicKeyHex;

/// Why a backup file cannot be opened.
enum BackupProblem {
  /// The password does not fit.
  wrongPassword,

  /// The file is a backup but cut short or changed.
  damaged,

  /// The file is no Teili backup at all.
  notBackup,

  /// A newer version of Teili wrote it.
  newer,

  /// The phone has too little free memory for the key derivation.
  memory,
}

class BackupException implements Exception {
  const BackupException(this.problem);
  final BackupProblem problem;

  @override
  String toString() => 'BackupException(${problem.name})';
}

/// Passwords for backup files need at least this many characters. A file
/// can be tried offline as often as one likes, so it is longer than for
/// move codes.
const minBackupPasswordLength = 10;

/// The first bytes of every backup file.
final backupMagic = ascii.encode('TEILIBAK');

/// The layout of the file. A higher one is from a newer version.
const backupFileVersion = 1;

/// The layout of what is inside. A higher one is from a newer version.
const backupContentVersion = 1;

/// The key derivation in the header. Only Argon2id so far.
const _kdfArgon2id = 1;

/// Argon2id settings for phones: 64 MiB, three passes, one lane, the second
/// choice of RFC 9106. They travel in the header, so later files can use
/// others without breaking older ones.
class BackupKdf {
  const BackupKdf({
    this.memoryKiB = 64 * 1024,
    this.iterations = 3,
    this.parallelism = 1,
  });

  final int memoryKiB;
  final int iterations;
  final int parallelism;

  /// The most a file may ask for, four times what Teili writes, so that a
  /// made-up header cannot make a phone run out of memory or work for
  /// minutes. Checked before any memory is reserved.
  static const maxMemoryKiB = 256 * 1024;
  static const maxIterations = 10;
  static const maxParallelism = 4;

  bool get sensible =>
      memoryKiB >= 8 * parallelism &&
      memoryKiB <= maxMemoryKiB &&
      iterations >= 1 &&
      iterations <= maxIterations &&
      parallelism >= 1 &&
      parallelism <= maxParallelism;
}

const _saltLength = 16;
const _nonceLength = 24;
const _checkLength = 16;
const _sumLength = 8;
const _macLength = 16;

/// magic | file version | kdf | memory | iterations | parallelism | salt
/// | nonce | check | sum of everything before it
const _headerLength =
    8 +
    1 +
    1 +
    4 +
    4 +
    1 +
    _saltLength +
    _nonceLength +
    _checkLength +
    _sumLength;

/// A name for a new backup file, with the date but without the person's
/// name, such as teili-backup-2026-12-29.teili.
String backupFileName(DateTime when) {
  String two(int n) => n.toString().padLeft(2, '0');
  return 'teili-backup-${when.year}-${two(when.month)}-${two(when.day)}.teili';
}

/// Whether [bytes] start like a backup file, so a wrong file is named as
/// such before asking for a password.
bool looksLikeBackup(List<int> bytes) {
  if (bytes.length < backupMagic.length) return false;
  for (var i = 0; i < backupMagic.length; i++) {
    if (bytes[i] != backupMagic[i]) return false;
  }
  return true;
}

/// Encrypts [backup] with [password] into the bytes of a backup file. The
/// key comes from Argon2id with a random salt, the content is compressed
/// and sealed with XChaCha20-Poly1305 under a random nonce, and the header
/// is authenticated with it. All of it runs on a second isolate, and the
/// plain content never leaves memory.
Future<Uint8List> sealBackup(
  IdentityBackup backup,
  String password, {
  BackupKdf kdf = const BackupKdf(),
}) {
  if (password.length < minBackupPasswordLength) {
    throw ArgumentError('Password too short');
  }
  if (!kdf.sensible) throw ArgumentError('Key derivation out of range');
  final json = backup.toJson();
  return _runKdf(() async {
    final salt = SecretKeyData.random(length: _saltLength).bytes;
    final nonce = SecretKeyData.random(length: _nonceLength).bytes;
    final key = await _deriveKey(password, salt, kdf);
    final header = BytesBuilder(copy: false)
      ..add(backupMagic)
      ..addByte(backupFileVersion)
      ..addByte(_kdfArgon2id)
      ..add(_u32(kdf.memoryKiB))
      ..add(_u32(kdf.iterations))
      ..addByte(kdf.parallelism)
      ..add(salt)
      ..add(nonce)
      ..add(await _check(key));
    header.add(await _sum(header.toBytes()));
    final head = header.toBytes();
    final plain = gzip.encode(utf8.encode(jsonEncode(json)));
    final box = await Xchacha20.poly1305Aead().encrypt(
      plain,
      secretKey: SecretKey(key),
      nonce: nonce,
      aad: head,
    );
    return Uint8List.fromList([...head, ...box.cipherText, ...box.mac.bytes]);
  });
}

/// Reverses [sealBackup]. Throws [BackupException] naming the problem: a
/// wrong password, a damaged file, no backup at all or one from a newer
/// version.
Future<IdentityBackup> openBackup(List<int> bytes, String password) {
  final data = Uint8List.fromList(bytes);
  return _runKdf(() async {
    if (!looksLikeBackup(data)) {
      throw const BackupException(BackupProblem.notBackup);
    }
    if (data.length <= 8) throw const BackupException(BackupProblem.damaged);
    if (data[8] > backupFileVersion) {
      throw const BackupException(BackupProblem.newer);
    }
    if (data.length < _headerLength + _macLength || data[8] < 1) {
      throw const BackupException(BackupProblem.damaged);
    }
    final sum = data.sublist(_headerLength - _sumLength, _headerLength);
    if (!_same(await _sum(data.sublist(0, _headerLength - _sumLength)), sum)) {
      throw const BackupException(BackupProblem.damaged);
    }
    if (data[9] != _kdfArgon2id) {
      throw const BackupException(BackupProblem.newer);
    }
    final view = ByteData.sublistView(data);
    final kdf = BackupKdf(
      memoryKiB: view.getUint32(10),
      iterations: view.getUint32(14),
      parallelism: data[18],
    );
    if (!kdf.sensible) throw const BackupException(BackupProblem.damaged);
    var at = 19;
    final salt = data.sublist(at, at += _saltLength);
    final nonce = data.sublist(at, at += _nonceLength);
    final check = data.sublist(at, at += _checkLength);
    final key = await _deriveKey(password, salt, kdf);
    if (!_same(await _check(key), check)) {
      throw const BackupException(BackupProblem.wrongPassword);
    }
    final List<int> plain;
    try {
      plain = await Xchacha20.poly1305Aead().decrypt(
        SecretBox(
          data.sublist(_headerLength, data.length - _macLength),
          nonce: nonce,
          mac: Mac(data.sublist(data.length - _macLength)),
        ),
        secretKey: SecretKey(key),
        aad: data.sublist(0, _headerLength),
      );
    } catch (_) {
      throw const BackupException(BackupProblem.damaged);
    }
    try {
      final json = jsonDecode(utf8.decode(gzip.decode(plain)));
      return IdentityBackup.fromJson((json as Map).cast());
    } on BackupException {
      rethrow;
    } catch (_) {
      throw const BackupException(BackupProblem.damaged);
    }
  });
}

/// Runs [work] on a second isolate. Running out of memory there, which the
/// key derivation can on a phone with little free memory, comes back as
/// [BackupProblem.memory] rather than as a damaged file.
Future<T> _runKdf<T>(Future<T> Function() work) async {
  try {
    return await Isolate.run(() async {
      try {
        return await work();
      } on OutOfMemoryError {
        throw const BackupException(BackupProblem.memory);
      }
    });
  } on OutOfMemoryError {
    throw const BackupException(BackupProblem.memory);
  }
}

Future<List<int>> _deriveKey(
  String password,
  List<int> salt,
  BackupKdf kdf,
) async {
  final key = await Argon2id(
    parallelism: kdf.parallelism,
    memory: kdf.memoryKiB,
    iterations: kdf.iterations,
    hashLength: 32,
  ).deriveKeyFromPassword(password: password, nonce: salt);
  return key.extractBytes();
}

/// Tells a wrong password from a damaged file: the start of a hash of the
/// key. It says nothing an attacker could not learn by trying to decrypt.
Future<List<int>> _check(List<int> key) async {
  final hash = await Sha256().hash([
    ...ascii.encode('teili-backup-check'),
    ...key,
  ]);
  return hash.bytes.sublist(0, _checkLength);
}

/// A short hash of the header, so that a damaged header is not taken for a
/// wrong password.
Future<List<int>> _sum(List<int> header) async =>
    (await Sha256().hash(header)).bytes.sublist(0, _sumLength);

List<int> _u32(int n) =>
    (ByteData(4)..setUint32(0, n)).buffer.asUint8List().toList();

bool _same(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var d = 0;
  for (var i = 0; i < a.length; i++) {
    d |= a[i] ^ b[i];
  }
  return d == 0;
}
