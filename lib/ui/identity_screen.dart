import 'package:material_ui/material_ui.dart';

import '../core/identity_move.dart';
import '../core/lightning.dart';
import '../l10n/app_localizations.dart';
import '../state/app_controller.dart';
import 'avatar.dart';
import 'backup_file.dart';
import 'close_route.dart';
import 'paste_code_dialog.dart';
import 'qr_scan_screen.dart';
import 'qr_show_screen.dart';
import 'settle_lightning.dart' show editLightningAddress;

Future<void> _editName(BuildContext context, AppController app) async {
  final l = AppLocalizations.of(context)!;
  final c = TextEditingController(text: app.displayName);
  final name = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l.homeYourName),
      content: TextField(controller: c, autofocus: true),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, c.text),
          child: Text(l.commonSave),
        ),
      ],
    ),
  );
  if (name != null && name.trim().isNotEmpty) {
    await app.setDisplayName(name);
  }
}

/// Who you are on this phone: avatar, name and Lightning address, and
/// moving all that to a new phone. Opened from the avatar on the home
/// screen.
class IdentityScreen extends StatelessWidget {
  const IdentityScreen({super.key, required this.app});
  final AppController app;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l.identityTitle)),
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
            Text(l.identityIntro),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(l.homeYourName),
              subtitle: Text(app.displayName),
              onTap: () => _editName(context, app),
            ),
            ListTile(
              leading: const Icon(Icons.bolt),
              title: Text(l.settingsLightningAddress),
              subtitle: Text(
                app.lightningAddress == null
                    ? l.settingsLightningAddressEmpty
                    : shortPayTarget(app.lightningAddress!),
              ),
              onTap: () => editLightningAddress(context, app),
            ),
            const Divider(),
            if (app.restoreUnfinished)
              ListTile(
                leading: Icon(
                  Icons.warning_amber,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: Text(l.identityRestoreUnfinished),
                onTap: () => restoreFromFile(context, app),
              ),
            if (app.otherPhoneSeenAt != null)
              ListTile(
                leading: Icon(
                  Icons.warning_amber,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: Text(l.identityOtherPhone),
                subtitle: Text(l.identityOtherPhoneInfo),
                isThreeLine: true,
                onTap: app.dismissOtherPhone,
              ),
            ListTile(
              leading: const Icon(Icons.phonelink_setup),
              title: Text(l.identityMove),
              subtitle: Text(l.identityMoveInfo),
              onTap: () => exportIdentity(context, app),
            ),
            ListTile(
              leading: const Icon(Icons.save_alt),
              title: Text(l.identityBackup),
              subtitle: Text(
                app.lastBackupAt == null
                    ? l.identityBackupNever
                    : l.identityBackupLast(
                        backupDate(context, app.lastBackupAt!),
                      ),
              ),
              onTap: () => backUpToFile(context, app),
            ),
            ListTile(
              leading: const Icon(Icons.restore),
              title: Text(l.restoreFromOldPhone),
              subtitle: Text(
                app.canChangeIdentity
                    ? l.identityRestoreInfo
                    : l.identityRestoreNotPossible,
              ),
              enabled: app.canChangeIdentity,
              onTap: () => restoreIdentity(context, app),
            ),
            ListTile(
              leading: const Icon(Icons.file_open_outlined),
              title: Text(l.identityRestoreFile),
              subtitle: Text(l.identityRestoreFileInfo),
              onTap: () => restoreFromFile(context, app),
            ),
            if (app.canChangeIdentity)
              ListTile(
                leading: const Icon(Icons.casino_outlined),
                title: Text(l.welcomeAnotherAvatar),
                subtitle: Text(l.identityAnotherAvatarInfo),
                onTap: () => app.rerollIdentity().catchError((Object _) {
                  if (context.mounted) {
                    _tell(context, l.identityRerollNotPossible);
                  }
                }),
              ),
          ],
        ),
      ),
    );
  }
}

/// Asks for a passphrase, then shows the move code as a QR code and text.
Future<void> exportIdentity(BuildContext context, AppController app) async {
  final l = AppLocalizations.of(context)!;
  final passphrase = await _askPassphrase(context, confirm: true);
  if (passphrase == null || !context.mounted) return;
  final move = app.identityMove();
  final code = await _whileBusy(
    context,
    passphrase.isEmpty ? l.identityPreparing : l.identityEncrypting,
    sealMove(move, passphrase),
  );
  if (code == null || !context.mounted) return;
  final groups = move.groups.length;
  final warning = passphrase.isEmpty
      ? l.identityWarningOpen
      : l.identityWarningSealed;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => QrShowScreen(
        title: l.identityMove,
        data: code,
        copyLabel: l.identityCopyCode,
        showText: true,
        explanation: passphrase.isEmpty
            ? l.identityMoveExplanationOpen(l.identityMoveGroups(groups))
            : l.identityMoveExplanationSealed(l.identityMoveGroups(groups)),
        warning: warning,
      ),
    ),
  );
}

/// Scans or pastes a move code, asks for its passphrase and continues as
/// that member. Returns true if the identity was restored.
Future<bool> restoreIdentity(BuildContext context, AppController app) async {
  if (!app.canChangeIdentity) return false;
  final l = AppLocalizations.of(context)!;
  final how = await showModalBottomSheet<String>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.qr_code_scanner),
            title: Text(l.identityScanFromOldPhone),
            onTap: () => Navigator.pop(context, 'scan'),
          ),
          ListTile(
            leading: const Icon(Icons.content_paste),
            title: Text(l.identityPasteCode),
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
          title: l.identityPasteFromOldPhone,
          hint: '$movePrefix…',
          isValid: looksLikeMoveCode,
        )
      : await Navigator.of(context).push<String>(
          MaterialPageRoute(
            builder: (_) => QrScanScreen(title: l.identityScanCode),
          ),
        );
  if (text == null || !context.mounted) return false;
  if (!looksLikeMoveCode(text)) {
    _tell(context, l.identityNotMoveCode);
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
      l.identityDecrypting,
      openMove(text, passphrase),
    );
    if (!context.mounted) return false;
    if (move == null) {
      if (!needsPassphrase) {
        _tell(context, l.identityCodeDamaged);
        return false;
      }
      error = l.identityWrongPassphrase;
      continue;
    }
    if (!app.canChangeIdentity) return false;
    await app.restoreIdentity(move);
    if (context.mounted) {
      _tell(
        context,
        move.groups.isEmpty
            ? l.identityWelcomeBack
            : l.identityWelcomeBackGroups,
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
  final close = showWaitingDialog(context, label);
  try {
    return await work;
  } catch (_) {
    return null;
  } finally {
    close();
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
    final l = AppLocalizations.of(context)!;
    final a = _first.text;
    if (!widget.confirm) return null;
    if (a.isNotEmpty && a.length < minPassphraseLength) {
      return l.passphraseMinLength(minPassphraseLength);
    }
    if (_second.text.isNotEmpty && _second.text != a) {
      return l.passphraseMismatch;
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
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(widget.confirm ? l.passphraseOptionalTitle : l.passphrase),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.confirm)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(l.passphraseInfo),
            ),
          TextField(
            controller: _first,
            autofocus: true,
            obscureText: _hidden,
            decoration: InputDecoration(
              labelText: l.passphrase,
              errorText: _first.text.isEmpty ? widget.error : null,
              errorMaxLines: 2,
              suffixIcon: IconButton(
                tooltip: _hidden ? l.commonShow : l.commonHide,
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
                labelText: l.passphraseAgain,
                errorText: _error,
              ),
              onChanged: (_) => setState(() {}),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.commonCancel),
        ),
        FilledButton(
          onPressed: _valid ? () => Navigator.pop(context, _first.text) : null,
          child: Text(
            widget.confirm && _first.text.isEmpty
                ? l.passphraseNone
                : l.commonContinue,
          ),
        ),
      ],
    );
  }
}
