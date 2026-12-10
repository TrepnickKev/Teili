import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../core/group_replica.dart';

/// One JSON file per group inside the app's private storage. This is the
/// only copy of the group on this phone; deleting it removes the group here.
class GroupStore {
  GroupStore([this._dirOverride]);
  final Directory? _dirOverride;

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

  Future<void> save(GroupReplica r) async {
    final dir = await _dir();
    final tmp = File('${dir.path}/${r.groupId}.json.tmp');
    await tmp.writeAsString(jsonEncode(r.toJson()), flush: true);
    await tmp.rename('${dir.path}/${r.groupId}.json');
  }

  Future<void> delete(String groupId) async {
    final f = File('${(await _dir()).path}/$groupId.json');
    if (await f.exists()) await f.delete();
  }
}
