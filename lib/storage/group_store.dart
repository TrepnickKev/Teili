import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../core/group_replica.dart';
import 'replace_file.dart';

/// One JSON file per group inside the app's private storage. This is the
/// only copy of the group on this phone; deleting it removes the group here.
class GroupStore {
  GroupStore([this._dirOverride]);
  final Directory? _dirOverride;

  /// Last pending write per group. Writes of one group run one after the
  /// other, so two saves never share the temp file.
  final Map<String, Future<void>> _writes = {};

  Future<Directory> _dir() async {
    final base = _dirOverride ?? await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/groups');
    await dir.create(recursive: true);
    return dir;
  }

  Future<List<GroupReplica>> loadAll() async {
    final dir = await _dir();
    final out = <GroupReplica>[];
    await for (final f in dir.list()) {
      if (f is! File || !f.path.endsWith('.json')) continue;
      try {
        out.add(
          GroupReplica.fromJson(
            jsonDecode(await f.readAsString()) as Map<String, Object?>,
          ),
        );
      } catch (_) {
        // A corrupt file must not take the other groups down with it.
      }
    }
    return out;
  }

  Future<void> save(GroupReplica r) {
    // Encode now, so the file holds the group as it is at this call.
    final json = jsonEncode(r.toJson());
    return _queue(r.groupId, () async {
      final dir = await _dir();
      final tmp = File('${dir.path}/${r.groupId}.json.tmp');
      await tmp.writeAsString(json, flush: true);
      await replaceFile(tmp, '${dir.path}/${r.groupId}.json');
    });
  }

  Future<void> delete(String groupId) => _queue(groupId, () async {
    final f = File('${(await _dir()).path}/$groupId.json');
    if (await f.exists()) await f.delete();
  });

  Future<void> _queue(String groupId, Future<void> Function() write) {
    final previous = _writes[groupId] ?? Future<void>.value();
    final next = previous.catchError((Object _) {}).then((_) => write());
    _writes[groupId] = next;
    next.whenComplete(() {
      if (identical(_writes[groupId], next)) _writes.remove(groupId);
    }).ignore();
    return next;
  }
}
