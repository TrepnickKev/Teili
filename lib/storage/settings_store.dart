import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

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
    await tmp.rename(f.path);
  }

  Future<bool> notificationsEnabled() async =>
      (await _read('settings.json'))['notifications'] == true;

  /// This phone's member id, so the background check can skip own changes
  /// without opening the keystore.
  Future<String?> me() async => (await _read('settings.json'))['me'] as String?;

  Future<void> setNotifications(bool enabled, String me) async {
    final json = await _read('settings.json');
    json['notifications'] = enabled;
    json['me'] = me;
    await _write('settings.json', json);
  }

  /// The app's language code ('en' or 'de'), or null to follow the phone.
  Future<String?> language() async =>
      (await _read('settings.json'))['language'] as String?;

  Future<void> setLanguage(String? code) async {
    final json = await _read('settings.json');
    if (code == null) {
      json.remove('language');
    } else {
      json['language'] = code;
    }
    await _write('settings.json', json);
  }

  /// 'light' or 'dark', or null to follow the phone.
  Future<String?> theme() async =>
      (await _read('settings.json'))['theme'] as String?;

  Future<void> setTheme(String? mode) async {
    final json = await _read('settings.json');
    if (mode == null) {
      json.remove('theme');
    } else {
      json['theme'] = mode;
    }
    await _write('settings.json', json);
  }

  Future<Set<String>> notifiedIds() async => {
    ...((await _read('notified.json'))['ids'] as List? ?? const [])
        .whereType<String>(),
  };

  Future<void> setNotifiedIds(Iterable<String> ids) async {
    final list = ids.toList();
    final keep = list.length > maxNotified
        ? list.sublist(list.length - maxNotified)
        : list;
    await _write('notified.json', {'ids': keep});
  }
}
