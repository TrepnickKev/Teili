import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../background/background_check.dart';
import '../state/app_controller.dart';
import '../storage/settings_store.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.app, this.store});
  final AppController app;

  /// Overridable for tests; defaults to the app's support directory.
  final SettingsStore? store;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final SettingsStore _store = widget.store ?? SettingsStore();
  bool? _notifications;

  @override
  void initState() {
    super.initState();
    _store.notificationsEnabled().then((v) {
      if (mounted) setState(() => _notifications = v);
    });
  }

  Future<void> _setNotifications(bool on) async {
    if (on && !await BackgroundCheck.requestPermission()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Tabkin may not show notifications. You can allow them in '
              'the Android settings.',
            ),
          ),
        );
      }
      return;
    }
    await _store.setNotifications(on, widget.app.me.publicKeyHex);
    if (on) {
      await BackgroundCheck.enable();
    } else {
      await BackgroundCheck.disable();
    }
    if (mounted) setState(() => _notifications = on);
  }

  Future<void> _about() async {
    final info = await PackageInfo.fromPlatform();
    if (!mounted) return;
    showAboutDialog(
      context: context,
      applicationName: 'Tabkin',
      applicationVersion: info.version,
      applicationLegalese: 'Licensed under the GNU GPL v3.',
      children: const [
        SizedBox(height: 16),
        Text(
          'Tabkin splits bills within a group. Each group lives only on its '
          'members\' phones and syncs directly between them, or through '
          'Nostr relays that only see encrypted data. There is no account '
          'and no Tabkin server. Once every member deletes a group, it is '
          'gone.',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final supported = BackgroundCheck.supported;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          SwitchListTile(
            secondary: const Icon(Icons.notifications_outlined),
            title: const Text('Notifications'),
            subtitle: Text(
              supported
                  ? 'Tells you about new bills and members while Tabkin is '
                        'closed. Tabkin checks the Nostr relays about every 15 '
                        'minutes, and Android may wait longer to save battery. '
                        'Groups set to WLAN Only are not checked.'
                  : 'Only available on Android for now.',
            ),
            isThreeLine: true,
            value: _notifications ?? false,
            onChanged: supported && _notifications != null
                ? _setNotifications
                : null,
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('About'),
            onTap: _about,
          ),
        ],
      ),
    );
  }
}
