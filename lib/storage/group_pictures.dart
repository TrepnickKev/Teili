import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// The background pictures of the groups, kept on this phone only and never
/// sent. One file per group, named with the group's id and when it was set,
/// so a new picture never shows an old one from the image cache.
class GroupPictures {
  GroupPictures([this._dirOverride]);
  final Directory? _dirOverride;

  final Map<String, File> _files = {};

  Future<Directory> _dir() async {
    final base = _dirOverride ?? await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/pictures');
    await dir.create(recursive: true);
    return dir;
  }

  /// Finds the pictures already saved. Call once at start.
  Future<void> load() async {
    final dir = await _dir();
    await for (final f in dir.list()) {
      if (f is! File) continue;
      final id = _groupOf(f);
      if (id == null) continue;
      final known = _files[id];
      // Should a crash have left two, the newer one counts.
      if (known == null || _stamp(f) > _stamp(known)) _files[id] = f;
    }
  }

  static String _name(File f) => f.uri.pathSegments.last;

  static String? _groupOf(File f) {
    final name = _name(f);
    final dash = name.lastIndexOf('-');
    return dash > 0 && name.endsWith('.jpg') ? name.substring(0, dash) : null;
  }

  static int _stamp(File f) {
    final name = _name(f);
    return int.tryParse(
          name.substring(name.lastIndexOf('-') + 1, name.length - 4),
        ) ??
        0;
  }

  /// The picture of [groupId], if it has one.
  File? of(String groupId) => _files[groupId];

  /// Makes a copy of [source] the picture of [groupId], in place of any
  /// earlier one.
  Future<File> set(String groupId, File source, {int? now}) async {
    final dir = await _dir();
    final stamp = now ?? DateTime.now().millisecondsSinceEpoch;
    final file = await source.copy('${dir.path}/$groupId-$stamp.jpg');
    _files[groupId] = file;
    await _deleteAll(groupId, keep: _name(file));
    return file;
  }

  /// Removes the picture of [groupId].
  Future<void> remove(String groupId) async {
    _files.remove(groupId);
    await _deleteAll(groupId);
  }

  Future<void> _deleteAll(String groupId, {String? keep}) async {
    final dir = await _dir();
    await for (final f in dir.list()) {
      if (f is File && _groupOf(f) == groupId && _name(f) != keep) {
        await _delete(f);
      }
    }
  }

  static Future<void> _delete(File f) async {
    try {
      await f.delete();
    } on FileSystemException {
      // Already gone.
    }
  }
}
