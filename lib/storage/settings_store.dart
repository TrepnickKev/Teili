import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'replace_file.dart';

/// Small JSON files next to the groups. `settings.json` is written by the
/// app, `notified.json` only by the background check, so the two never
/// overwrite each other.
class SettingsStore {
  SettingsStore([this._dirOverride]);
  final Directory? _dirOverride;

  static const maxNotified = 1000;

  Future<File> _file(String name) async {
    final base = _dirOverride ?? await getApplicationSupportDirectory();
    return File('${base.path}/$name');
  }

  Future<Map<String, Object?>> _read(String name) async {
    try {
      final f = await _file(name);
      if (!await f.exists()) return {};
      return (jsonDecode(await f.readAsString()) as Map).cast();
    } catch (_) {
      return {};
    }
  }

  Future<void> _write(String name, Map<String, Object?> json) async {
    final f = await _file(name);
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(json), flush: true);
    await replaceFile(tmp, f.path);
  }

  /// The last pending change per file, shared by every store in this
  /// isolate, so two changes at once never overwrite each other's keys.
  static final Map<String, Future<void>> _queues = {};

  /// Reads [name], lets [change] edit it and writes it back, one change
  /// per file at a time.
  Future<void> _update(
    String name,
    void Function(Map<String, Object?> json) change,
  ) async {
    final path = (await _file(name)).path;
    final previous = _queues[path] ?? Future<void>.value();
    final done = previous.catchError((_) {}).then((_) async {
      final json = await _read(name);
      change(json);
      await _write(name, json);
    });
    _queues[path] = done;
    try {
      await done;
    } finally {
      if (identical(_queues[path], done)) _queues.remove(path);
    }
  }

  /// A text setting, or null when it is missing or not text.
  Future<String?> _string(String key) async {
    final value = (await _read('settings.json'))[key];
    return value is String ? value : null;
  }

  Future<bool> notificationsEnabled() async =>
      (await _read('settings.json'))['notifications'] == true;

  /// This phone's member id, so the background check can skip own changes
  /// without opening the keystore.
  Future<String?> me() => _string('me');

  Future<void> setNotifications(bool enabled, String me) =>
      _update('settings.json', (json) {
        json['notifications'] = enabled;
        json['me'] = me;
      });

  /// The app's language code ('en' or 'de'), or null to follow the phone.
  Future<String?> language() => _string('language');

  Future<void> setLanguage(String? code) => _update('settings.json', (json) {
    if (code == null) {
      json.remove('language');
    } else {
      json['language'] = code;
    }
  });

  /// 'light' or 'dark', or null to follow the phone.
  Future<String?> theme() => _string('theme');

  Future<void> setTheme(String? mode) => _update('settings.json', (json) {
    if (mode == null) {
      json.remove('theme');
    } else {
      json['theme'] = mode;
    }
  });

  /// How the groups are sorted on the main screen ('name' or
  /// 'favorites'), or null for the latest change first.
  Future<String?> groupOrder() => _string('groupOrder');

  Future<void> setGroupOrder(String? order) => _update('settings.json', (json) {
    if (order == null) {
      json.remove('groupOrder');
    } else {
      json['groupOrder'] = order;
    }
  });

  /// The ids of the groups marked as favorites on this phone. Never synced.
  Future<Set<String>> favorites() async => {
    ...((await _read('settings.json'))['favorites'] as List? ?? const [])
        .whereType<String>(),
  };

  Future<void> setFavorites(Iterable<String> ids) => _update(
    'settings.json',
    (json) => json['favorites'] = (ids.toList()..sort()),
  );

  /// When this phone last saved a backup file, or null. Never in the file.
  Future<int?> lastBackupAt() async =>
      ((await _read('settings.json'))['lastBackupAt'] as num?)?.toInt();

  Future<void> setLastBackupAt(int at) =>
      _update('settings.json', (json) => json['lastBackupAt'] = at);

  /// When this phone last noticed another phone writing as the same
  /// member, or null.
  Future<int?> otherPhoneSeenAt() async =>
      ((await _read('settings.json'))['otherPhoneSeenAt'] as num?)?.toInt();

  Future<void> setOtherPhoneSeenAt(int? at) => _update('settings.json', (json) {
    if (at == null) {
      json.remove('otherPhoneSeenAt');
    } else {
      json['otherPhoneSeenAt'] = at;
    }
  });

  /// The member a restore from a file is under way for, set before its
  /// groups are saved and cleared once the identity follows, or null.
  Future<String?> restoringMember() async =>
      (await _read('settings.json'))['restoringMember'] as String?;

  Future<void> setRestoringMember(String? id) =>
      _update('settings.json', (json) {
        if (id == null) {
          json.remove('restoringMember');
        } else {
          json['restoringMember'] = id;
        }
      });

  Future<Set<String>> notifiedIds() async => {
    ...((await _read('notified.json'))['ids'] as List? ?? const [])
        .whereType<String>(),
  };

  Future<void> setNotifiedIds(Iterable<String> ids) async {
    final list = ids.toList();
    final keep = list.length > maxNotified
        ? list.sublist(list.length - maxNotified)
        : list;
    await _update('notified.json', (json) => json['ids'] = keep);
  }
}
