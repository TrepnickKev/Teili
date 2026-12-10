import 'package:material_ui/material_ui.dart';

import 'state/app_controller.dart';
import 'ui/avatar.dart';
import 'ui/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final app = AppController()..init();
  runApp(PeerSplitApp(app: app));
}

class PeerSplitApp extends StatelessWidget {
  const PeerSplitApp({super.key, required this.app});
  final AppController app;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'PeerSplit',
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

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Same generator as EmberSpark, seeded with this phone's new key.
            MemberAvatar(widget.app.me.publicKeyHex, size: 120),
            const SizedBox(height: 24),
            const Text(
              'This is you. Your avatar comes from a key created on this '
              'phone; there is no account and no server.',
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
          ],
        ),
      ),
    ),
  );
}
