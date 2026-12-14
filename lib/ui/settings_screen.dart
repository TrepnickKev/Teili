import 'package:material_ui/material_ui.dart';

import '../core/lightning.dart';
import '../background/background_check.dart';
import '../l10n/app_localizations.dart';
import '../state/app_controller.dart';
import '../storage/settings_store.dart';
import 'about_screen.dart';
import 'identity_screen.dart';
import 'settle_lightning.dart';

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
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.settingsNotificationsDenied,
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

  /// Language names, always written in their own language.
  static const _languages = {'en': 'English', 'de': 'Deutsch'};

  Future<void> _chooseLanguage() async {
    final l = AppLocalizations.of(context)!;
    final current = widget.app.locale?.languageCode ?? '';
    final picked = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.settingsLanguage),
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        content: RadioGroup<String>(
          groupValue: current,
          onChanged: (v) => Navigator.pop(context, v),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<String>(
                value: '',
                title: Text(l.settingsLanguageSystem),
              ),
              for (final e in _languages.entries)
                RadioListTile<String>(value: e.key, title: Text(e.value)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.commonCancel),
          ),
        ],
      ),
    );
    if (picked == null || picked == current) return;
    await widget.app.setLocale(picked.isEmpty ? null : Locale(picked));
    if (mounted) setState(() {});
  }

  String _themeName(AppLocalizations l, ThemeMode mode) => switch (mode) {
    ThemeMode.light => l.settingsThemeLight,
    ThemeMode.dark => l.settingsThemeDark,
    ThemeMode.system => l.settingsThemeSystem,
  };

  Future<void> _chooseTheme() async {
    final l = AppLocalizations.of(context)!;
    final current = widget.app.themeMode;
    final picked = await showDialog<ThemeMode>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.settingsTheme),
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        content: RadioGroup<ThemeMode>(
          groupValue: current,
          onChanged: (v) => Navigator.pop(context, v),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final mode in [
                ThemeMode.system,
                ThemeMode.light,
                ThemeMode.dark,
              ])
                RadioListTile<ThemeMode>(
                  value: mode,
                  title: Text(_themeName(l, mode)),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.commonCancel),
          ),
        ],
      ),
    );
    if (picked == null || picked == current) return;
    await widget.app.setThemeMode(picked);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final supported = BackgroundCheck.supported;
    final language = widget.app.locale?.languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(l.settingsTitle)),
      body: ListView(
        children: [
          SwitchListTile(
            secondary: const Icon(Icons.notifications_outlined),
            title: Text(l.settingsNotifications),
            subtitle: Text(
              supported
                  ? l.settingsNotificationsInfo
                  : l.settingsNotificationsAndroidOnly,
            ),
            isThreeLine: true,
            value: _notifications ?? false,
            onChanged: supported && _notifications != null
                ? _setNotifications
                : null,
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.language),
            title: Text(l.settingsLanguage),
            subtitle: Text(_languages[language] ?? l.settingsLanguageSystem),
            onTap: _chooseLanguage,
          ),
          ListTile(
            leading: const Icon(Icons.brightness_6_outlined),
            title: Text(l.settingsTheme),
            subtitle: Text(_themeName(l, widget.app.themeMode)),
            onTap: _chooseTheme,
          ),
          ListenableBuilder(
            listenable: widget.app,
            builder: (context, _) => ListTile(
              leading: const Icon(Icons.bolt),
              title: Text(l.settingsLightningAddress),
              subtitle: Text(
                widget.app.lightningAddress == null
                    ? l.settingsLightningAddressEmpty
                    : shortPayTarget(widget.app.lightningAddress!),
              ),
              onTap: () => editLightningAddress(context, widget.app),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.badge_outlined),
            title: Text(l.settingsIdentity),
            subtitle: Text(l.settingsIdentityInfo),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => IdentityScreen(app: widget.app),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(l.settingsAbout),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
            ),
          ),
        ],
      ),
    );
  }
}
