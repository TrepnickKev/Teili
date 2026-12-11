import 'dart:io';
import 'dart:ui';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:workmanager/workmanager.dart';

import '../l10n/app_localizations.dart';

import '../storage/group_store.dart';
import '../storage/settings_store.dart';
import '../sync/nostr_sync.dart';
import 'news.dart';

/// Notifications while Tabkin is closed.
///
/// Nostr relays cannot push to a phone, and Tabkin has no server of its own
/// to do it. So Android's WorkManager wakes the app about every 15 minutes
/// (Android may wait longer to save battery), the app asks the relays for
/// new entries and shows a notification for changes by other members. Only
/// groups using Nostr relays can be checked. Android only for now.
class BackgroundCheck {
  static const _task = 'tabkin-news-check';
  static AndroidNotificationDetails _channel(AppLocalizations l) =>
      AndroidNotificationDetails(
        'news',
        l.newsChannelName,
        channelDescription: l.newsChannelDescription,
      );

  /// The strings for the language chosen in Settings, else the phone's
  /// language if Tabkin has it, else English. Runs without a widget tree.
  static Future<AppLocalizations> localizations(SettingsStore settings) async {
    var code = await settings.language();
    if (code == null) {
      final system = PlatformDispatcher.instance.locale.languageCode;
      code =
          AppLocalizations.supportedLocales.any((l) => l.languageCode == system)
          ? system
          : 'en';
    }
    return lookupAppLocalizations(Locale(code));
  }

  static bool get supported => Platform.isAndroid;

  static final _notifications = FlutterLocalNotificationsPlugin();

  static Future<void> _initNotifications() => _notifications.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ),
  );

  /// Call once at app start, before [enable] or [disable].
  static Future<void> initialize() async {
    if (!supported) return;
    await Workmanager().initialize(callbackDispatcher);
  }

  /// Asks for the notification permission (Android 13+). False if denied.
  static Future<bool> requestPermission() async {
    if (!supported) return false;
    await _initNotifications();
    final android = _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? true;
  }

  static Future<void> enable() async {
    if (!supported) return;
    await Workmanager().registerPeriodicTask(
      _task,
      _task,
      frequency: const Duration(minutes: 15),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  }

  static Future<void> disable() async {
    if (!supported) return;
    await Workmanager().cancelByUniqueName(_task);
  }

  /// One background round: fetch from the relays, notify, remember what
  /// was announced. Never writes the groups themselves.
  static Future<void> run({
    GroupStore? groups,
    SettingsStore? settings,
    NostrSync? nostr,
    Future<void> Function(int id, String title, String body)? notify,
  }) async {
    final settingsStore = settings ?? SettingsStore();
    if (!await settingsStore.notificationsEnabled()) return;
    final l = await localizations(settingsStore);
    final me = await settingsStore.me() ?? '';
    final notified = await settingsStore.notifiedIds();
    final relaySync = nostr ?? NostrSync();
    final show =
        notify ??
        (int id, String title, String body) => _show(id, title, body, l);
    final newIds = <String>[];
    for (final g in await (groups ?? GroupStore()).loadAll()) {
      // A group moved from an old phone has no history here yet: every
      // entry would look new, so leave it to the app to fill in first.
      if (g.state.creator == null) continue;
      final relays = g.relays;
      if (relays.isEmpty) continue;
      try {
        final remote = await relaySync.fetch(g, relays);
        final news = await newsFor(g, remote, me, notified, l);
        if (news == null) continue;
        newIds.addAll(news.eventIds);
        if (news.lines.isNotEmpty) {
          await show(
            // Same id per group, so a newer note replaces the older one.
            int.parse(g.groupId.substring(0, 7), radix: 16),
            news.groupName,
            news.body,
          );
        }
      } catch (_) {
        // Relays unreachable; next round.
      }
    }
    if (newIds.isNotEmpty) {
      await settingsStore.setNotifiedIds([...notified, ...newIds]);
    }
  }

  static Future<void> _show(
    int id,
    String title,
    String body,
    AppLocalizations l,
  ) async {
    await _initNotifications();
    await _notifications.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(android: _channel(l)),
    );
  }
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, input) async {
    DartPluginRegistrant.ensureInitialized();
    await BackgroundCheck.run();
    return true;
  });
}
