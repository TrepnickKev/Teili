import 'package:material_ui/material_ui.dart';

import 'background/background_check.dart';
import 'l10n/app_localizations.dart';
import 'state/app_controller.dart';
import 'ui/avatar.dart';
import 'ui/backup_file.dart';
import 'ui/home_screen.dart';
import 'ui/identity_screen.dart';
import 'ui/incoming_links.dart';
import 'ui/ocr_licenses.dart';
import 'ui/receipt_scan.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  BackgroundCheck.initialize().ignore();
  startIncomingLinks();
  registerOcrLicenses();
  discardLostReceiptPhotos().ignore();
  final app = AppController();
  // A small file read, so the first frame already has the chosen theme.
  await app.loadAppearance();
  app.init();
  runApp(TeiliApp(app: app));
}

class TeiliApp extends StatelessWidget {
  const TeiliApp({super.key, required this.app});
  final AppController app;

  // Built once: the app root rebuilds on every change, also each sync.
  static final _light = ThemeData(colorSchemeSeed: Colors.teal);
  static final _dark = ThemeData(
    colorSchemeSeed: Colors.teal,
    brightness: Brightness.dark,
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: app,
    // Rebuilt on every change, so a new language or theme applies right away.
    builder: (context, _) => MaterialApp(
      title: 'Teili',
      theme: _light,
      darkTheme: _dark,
      themeMode: app.themeMode,
      locale: app.locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: !app.ready
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : app.displayName.isEmpty
          ? _Welcome(app: app)
          : HomeScreen(app: app),
    ),
  );
}

class _Welcome extends StatefulWidget {
  const _Welcome({required this.app});
  final AppController app;

  @override
  State<_Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<_Welcome> {
  final _name = TextEditingController();
  bool _rolling = false;

  Future<void> _reroll() async {
    setState(() => _rolling = true);
    try {
      await widget.app.rerollIdentity();
    } on StateError {
      // A restore got in first; keep what it brought.
    } finally {
      if (mounted) setState(() => _rolling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              children: [
                // Same generator as EmberSpark, seeded with this phone's key.
                MemberAvatar(widget.app.me.publicKeyHex, size: 120),
                const SizedBox(height: 8),
                TextButton.icon(
                  icon: const Icon(Icons.casino_outlined),
                  label: Text(l.welcomeAnotherAvatar),
                  onPressed: _rolling ? null : _reroll,
                ),
                const SizedBox(height: 16),
                Text(l.welcomeIntro, textAlign: TextAlign.center),
                const SizedBox(height: 24),
                TextField(
                  controller: _name,
                  decoration: InputDecoration(labelText: l.welcomeNameLabel),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () {
                    if (_name.text.trim().isNotEmpty) {
                      widget.app.setDisplayName(_name.text);
                    }
                  },
                  child: Text(l.commonContinue),
                ),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  icon: const Icon(Icons.restore),
                  label: Text(l.restoreFromOldPhone),
                  onPressed: _rolling
                      ? null
                      : () => restoreIdentity(context, widget.app),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.file_open_outlined),
                  label: Text(l.identityRestoreFile),
                  onPressed: _rolling
                      ? null
                      : () => restoreFromFile(context, widget.app),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
