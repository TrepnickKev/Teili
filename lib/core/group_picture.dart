import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/dart.dart';

import 'bytes.dart';

/// The background picture every member of a group sees.
///
/// The picture itself never goes into the signed log. The log only holds a
/// groupPictureSet event with the picture's SHA-256, so the log stays small
/// and an old picture does not stay in it forever. The bytes travel next to
/// the log, in the Wi-Fi sync and as encrypted relay events of their own,
/// and are only shown once they match that hash.
class GroupPicture {
  const GroupPicture({
    required this.hash,
    required this.mime,
    required this.size,
  });

  /// SHA-256 of the picture, in hex.
  final String hash;
  final String mime;

  /// Size in bytes, at most [maxPictureBytes].
  final int size;

  /// Reads the body of a groupPictureSet event, or null if it is not one
  /// Teili can show.
  static GroupPicture? fromBody(Map<String, Object?> b) {
    final hash = b['hash'];
    final mime = b['mime'];
    final size = b['size'];
    if (hash is! String || !RegExp(r'^[0-9a-f]{64}$').hasMatch(hash)) {
      return null;
    }
    if (mime is! String || !mime.startsWith('image/')) return null;
    if (size is! int || size <= 0 || size > maxPictureBytes) return null;
    return GroupPicture(hash: hash, mime: mime, size: size);
  }

  Map<String, Object?> toBody() => {'hash': hash, 'mime': mime, 'size': size};
}

/// Largest picture a group can have. Pictures are made smaller on the phone
/// before they are shared, see [pictureTargetBytes].
const maxPictureBytes = 160 * 1024;

/// What the phone aims for when it makes a picture smaller.
const pictureTargetBytes = 120 * 1024;

/// Bytes of picture per relay event. Base64 twice over, once in the chunk
/// and once around the encrypted content, makes about 73 KB per event,
/// well below the 128 KB the strictest default relay (nos.lol) takes.
const pictureChunkBytes = 40 * 1024;

/// Most chunks a picture can have.
const maxPictureChunks =
    (maxPictureBytes + pictureChunkBytes - 1) ~/ pictureChunkBytes;

/// SHA-256 of [bytes], in hex.
String pictureHash(List<int> bytes) =>
    toHex(const DartSha256().hashSync(bytes).bytes);

/// Splits [bytes] into the chunks sent to relays. Each one says which
/// picture it belongs to, its place and how many there are.
List<Map<String, Object?>> pictureChunks(Uint8List bytes) {
  if (bytes.isEmpty || bytes.length > maxPictureBytes) {
    throw ArgumentError('Picture of ${bytes.length} bytes');
  }
  final hash = pictureHash(bytes);
  final n = (bytes.length + pictureChunkBytes - 1) ~/ pictureChunkBytes;
  return [
    for (var i = 0; i < n; i++)
      {
        'h': hash,
        'i': i,
        'n': n,
        'd': base64.encode(
          bytes.sublist(
            i * pictureChunkBytes,
            i == n - 1 ? bytes.length : (i + 1) * pictureChunkBytes,
          ),
        ),
      },
  ];
}

/// Puts the picture with [hash] together from [chunks], which may hold
/// chunks of other pictures, repeats and junk. Returns null until every
/// chunk is there and the whole matches [hash].
Uint8List? assemblePicture(String hash, Iterable<Object?> chunks) {
  final parts = <int, Uint8List>{};
  int? count;
  for (final c in chunks) {
    if (c is! Map || c['h'] != hash) continue;
    final i = c['i'];
    final n = c['n'];
    final d = c['d'];
    if (i is! int || n is! int || d is! String) continue;
    if (n < 1 || n > maxPictureChunks || i < 0 || i >= n) continue;
    if (count != null && count != n) return null;
    count = n;
    try {
      parts[i] = base64.decode(d);
    } on FormatException {
      continue;
    }
  }
  if (count == null || parts.length != count) return null;
  final out = BytesBuilder(copy: false);
  for (var i = 0; i < count; i++) {
    out.add(parts[i]!);
  }
  final bytes = out.takeBytes();
  if (bytes.length > maxPictureBytes || pictureHash(bytes) != hash) {
    return null;
  }
  return bytes;
}

/// What this phone knows about the group picture on one relay: which
/// picture, when it last put it there, saw it there or tried to, and how
/// often in a row the relay refused it. Local only, never synced.
class PictureOnRelay {
  const PictureOnRelay(this.hash, this.at, {this.failures = 0});

  /// The picture's hash, so a record never counts for a newer picture.
  final String hash;

  /// Milliseconds since 1970.
  final int at;

  /// Refused or unconfirmed uploads in a row, 0 once it is there.
  final int failures;

  /// How long to leave the relay alone after [at]: the refresh time once
  /// the picture is there, a day after the first refusal and the refresh
  /// time after more.
  Duration wait(Duration refresh) => switch (failures) {
    0 => refresh,
    1 => const Duration(days: 1),
    _ => refresh,
  };

  /// True if the relay should be left alone for [hash] at [now].
  bool covers(String hash, int now, Duration refresh) =>
      this.hash == hash && now - at < wait(refresh).inMilliseconds;

  Map<String, Object?> toJson() => {
    'hash': hash,
    'at': at,
    if (failures > 0) 'failures': failures,
  };

  static PictureOnRelay? fromJson(Object? json) {
    if (json is! Map) return null;
    final hash = json['hash'];
    final at = json['at'];
    final failures = json['failures'] ?? 0;
    if (hash is! String || at is! int || failures is! int) return null;
    return PictureOnRelay(hash, at, failures: failures);
  }
}
