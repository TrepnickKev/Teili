import 'package:material_ui/material_ui.dart';

import '../core/identity_move.dart';
import '../state/app_controller.dart';
import 'avatar.dart';
import 'paste_code_dialog.dart';
import 'qr_scan_screen.dart';
import 'qr_show_screen.dart';

/// Who you are on this phone, and moving that to a new phone.
class IdentityScreen extends StatelessWidget {
  const IdentityScreen({super.key, required this.app});
  final AppController app;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Your identity')),
    body: ListenableBuilder(
      listenable: app,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(child: MemberAvatar(app.me.publicKeyHex, size: 96)),
          const SizedBox(height: 12),
          Center(
            child: Text(
              app.displayName,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Your avatar and member id come from a key that exists only on '
            'this phone. To keep them on a new phone, move them with a code, '
            'optionally protected by a passphrase. Your groups come along '
            'too.',
          ),
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.phonelink_setup),
            title: const Text('Move to a new phone'),
            subtitle: const Text('Shows a code to scan on the new phone'),
            onTap: () => exportIdentity(context, app),
          ),
          ListTile(
            leading: const Icon(Icons.restore),
            title: const Text('Restore from old phone'),
            subtitle: Text(
              app.canChangeIdentity
                  ? 'Continue as the member you were on your old phone'
                  : 'Only possible before this phone has any group',
            ),
            enabled: app.canChangeIdentity,
            onTap: () => restoreIdentity(context, app),
          ),
          if (app.canChangeIdentity)
            ListTile(
              leading: const Icon(Icons.casino_outlined),
              title: const Text('Another avatar'),
              subtitle: const Text(
                'Rolls a new key. Possible until you create or join a group.',
              ),
              onTap: () => app.rerollIdentity().catchError((Object _) {
                if (context.mounted) {
                  _tell(context, 'Not possible any more: you are in a group');
                }
              }),
            ),
        ],
      ),
    ),
  );
}

/// Asks for a passphrase, then shows the move code as a QR code and text.
Future<void> exportIdentity(BuildContext context, AppController app) async {
  final passphrase = await _askPassphrase(context, confirm: true);
  if (passphrase == null || !context.mounted) return;
  final move = app.identityMove();
  final code = await _whileBusy(
    context,
    passphrase.isEmpty ? 'Preparing…' : 'Encrypting…',
    sealMove(move, passphrase),
  );
  if (code == null || !context.mounted) return;
  final groups = move.groups.length;
  final warning =
      '${passphrase.isEmpty ? _openWarning : _sealedWarning} After moving, '
      'stop using Tabkin on this phone and delete the app: the same identity '
      'on two phones at once causes conflicts.';
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => QrShowScreen(
        title: 'Move to a new phone',
        data: code,
        copyLabel: 'Copy code',
        showText: true,
        explanation:
            'On the new phone, install Tabkin, tap "Restore from old phone" '
            'and scan this code or paste it'
            '${passphrase.isEmpty ? '. ' : ', then enter your passphrase. '}'
            'Your avatar, your name and '
            '${groups == 1 ? 'your group' : 'your $groups groups'} come '
            'along. The bills arrive from the other members and the relays.',
        warning: warning,
      ),
    ),
  );
}

const _sealedWarning =
    'Anyone with this code and your passphrase can act as you in all your '
    'groups.';
const _openWarning =
    'This code has no passphrase: anyone who sees it can act as you in all '
    'your groups. Only show it to your new phone. Do not send it through a '
    'chat and do not take a screenshot of it.';

/// Scans or pastes a move code, asks for its passphrase and continues as
/// that member. Returns true if the identity was restored.
Future<bool> restoreIdentity(BuildContext context, AppController app) async {
  if (!app.canChangeIdentity) return false;
  final how = await showModalBottomSheet<String>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.qr_code_scanner),
            title: const Text('Scan code from old phone'),
            onTap: () => Navigator.pop(context, 'scan'),
          ),
          ListTile(
            leading: const Icon(Icons.content_paste),
            title: const Text('Paste code'),
            onTap: () => Navigator.pop(context, 'paste'),
          ),
        ],
      ),
    ),
  );
  if (how == null || !context.mounted) return false;
  final text = how == 'paste'
      ? await showPasteCodeDialog(
          context,
          title: 'Paste code from old phone',
          hint: '$movePrefix…',
          isValid: looksLikeMoveCode,
        )
      : await Navigator.of(context).push<String>(
          MaterialPageRoute(
            builder: (_) => const QrScanScreen(title: 'Scan code'),
          ),
        );
  if (text == null || !context.mounted) return false;
  if (!looksLikeMoveCode(text)) {
    _tell(context, 'That is not a Tabkin move code');
    return false;
  }
  final needsPassphrase = moveNeedsPassphrase(text);
  String? error;
  while (true) {
    if (!context.mounted) return false;
    final passphrase = needsPassphrase
        ? await _askPassphrase(context, confirm: false, error: error)
        : '';
    if (passphrase == null || !context.mounted) return false;
    final move = await _whileBusy(
      context,
      'Decrypting…',
      openMove(text, passphrase),
    );
    if (!context.mounted) return false;
    if (move == null) {
      if (!needsPassphrase) {
        _tell(context, 'The code is incomplete or damaged');
        return false;
      }
      error = 'Wrong passphrase, or the code is incomplete';
      continue;
    }
    if (!app.canChangeIdentity) return false;
    await app.restoreIdentity(move);
    if (context.mounted) {
      _tell(
        context,
        move.groups.isEmpty
            ? 'Welcome back'
            : 'Welcome back. Your groups fill in at the next sync.',
      );
    }
    return true;
  }
}

void _tell(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

/// Runs [work] behind a small progress dialog. Returns null if it failed.
Future<T?> _whileBusy<T>(
  BuildContext context,
  String label,
  Future<T> work,
) async {
  final navigator = Navigator.of(context);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 20),
            Text(label),
          ],
        ),
      ),
    ),
  ).ignore();
  try {
    return await work;
  } catch (_) {
    return null;
  } finally {
    navigator.pop();
  }
}

Future<String?> _askPassphrase(
  BuildContext context, {
  required bool confirm,
  String? error,
}) => showDialog<String>(
  context: context,
  builder: (context) => _PassphraseDialog(confirm: confirm, error: error),
);

class _PassphraseDialog extends StatefulWidget {
  const _PassphraseDialog({required this.confirm, this.error});
  final bool confirm;

  /// Why the last attempt failed, shown until the user types.
  final String? error;

  @override
  State<_PassphraseDialog> createState() => _PassphraseDialogState();
}

class _PassphraseDialogState extends State<_PassphraseDialog> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  bool _hidden = true;

  String? get _error {
    final a = _first.text;
    if (!widget.confirm) return null;
    if (a.isNotEmpty && a.length < minPassphraseLength) {
      return 'At least $minPassphraseLength characters';
    }
    if (_second.text.isNotEmpty && _second.text != a) {
      return 'The two entries differ';
    }
    return null;
  }

  /// Exporting allows an empty passphrase, for moving between your own
  /// phones at home.
  bool get _valid => widget.confirm
      ? (_first.text.isEmpty && _second.text.isEmpty) ||
            (_first.text.length >= minPassphraseLength &&
                _second.text == _first.text)
      : _first.text.isNotEmpty;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.confirm ? 'Passphrase (optional)' : 'Passphrase'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.confirm)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'If you set one, you need it on the new phone. Without one, '
              'anyone who sees the code can act as you.',
            ),
          ),
        TextField(
          controller: _first,
          autofocus: true,
          obscureText: _hidden,
          decoration: InputDecoration(
            labelText: 'Passphrase',
            errorText: _first.text.isEmpty ? widget.error : null,
            errorMaxLines: 2,
            suffixIcon: IconButton(
              tooltip: _hidden ? 'Show' : 'Hide',
              icon: Icon(_hidden ? Icons.visibility : Icons.visibility_off),
              onPressed: () => setState(() => _hidden = !_hidden),
            ),
          ),
          onChanged: (_) => setState(() {}),
        ),
        if (widget.confirm)
          TextField(
            controller: _second,
            obscureText: _hidden,
            decoration: InputDecoration(
              labelText: 'Same passphrase again',
              errorText: _error,
            ),
            onChanged: (_) => setState(() {}),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _valid ? () => Navigator.pop(context, _first.text) : null,
        child: Text(
          widget.confirm && _first.text.isEmpty
              ? 'Without passphrase'
              : 'Continue',
        ),
      ),
    ],
  );
}
