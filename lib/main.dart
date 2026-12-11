import 'package:material_ui/material_ui.dart';

import 'background/background_check.dart';
import 'state/app_controller.dart';
import 'ui/avatar.dart';
import 'ui/home_screen.dart';
import 'ui/identity_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  BackgroundCheck.initialize().ignore();
  final app = AppController()..init();
  runApp(TabkinApp(app: app));
}

class TabkinApp extends StatelessWidget {
  const TabkinApp({super.key, required this.app});
  final AppController app;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Tabkin',
    theme: ThemeData(colorSchemeSeed: Colors.teal),
    darkTheme: ThemeData(
      colorSchemeSeed: Colors.teal,
      brightness: Brightness.dark,
    ),
    home: ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        if (!app.ready) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (app.displayName.isEmpty) return _Welcome(app: app);
        return HomeScreen(app: app);
      },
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
  Widget build(BuildContext context) => Scaffold(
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
                label: const Text('Another avatar'),
                onPressed: _rolling ? null : _reroll,
              ),
              const SizedBox(height: 16),
              const Text(
                'This is you. Your avatar comes from a key created on this '
                'phone. There is no account and no server. Roll until you '
                'like it: it stays fixed once you create or join a group, also '
                'when you move to a new phone later.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _name,
                decoration: const InputDecoration(
                  labelText: 'Your name, as friends see it',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  if (_name.text.trim().isNotEmpty) {
                    widget.app.setDisplayName(_name.text);
                  }
                },
                child: const Text('Continue'),
              ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                icon: const Icon(Icons.restore),
                label: const Text('Restore from old phone'),
                onPressed: _rolling
                    ? null
                    : () => restoreIdentity(context, widget.app),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
