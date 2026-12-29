import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/identity_backup.dart';
import '../l10n/app_localizations.dart';
import '../state/app_controller.dart';
import 'avatar.dart';
import 'close_route.dart';

const _channel = MethodChannel('teili/backup');

/// The Argon2id settings for new backup files. Tests use quicker ones.
@visibleForTesting
BackupKdf backupKdfForFiles = const BackupKdf();

/// The same password typed on another keyboard can be other code points.
/// NFC makes them the same before the key is derived.
Future<String> _nfc(String text) async {
  try {
    return await _channel.invokeMethod<String>('nfc', {'text': text}) ?? text;
  } on MissingPluginException {
    return text;
  }
}

/// Shows [dialog] with screenshots and the picture in recent apps blocked.
Future<String?> _secretDialog(BuildContext context, Widget dialog) async {
  Future<void> secure(bool on) async {
    try {
      await _channel.invokeMethod<void>('secure', {'on': on});
    } on MissingPluginException {
      // Not on this platform.
    }
  }

  await secure(true);
  try {
    if (!context.mounted) return null;
    return await showDialog<String>(context: context, builder: (_) => dialog);
  } finally {
    await secure(false);
  }
}

/// The message for a problem with a backup file.
String _problemText(AppLocalizations l, BackupProblem problem) =>
    switch (problem) {
      BackupProblem.notBackup => l.backupNotBackup,
      BackupProblem.newer => l.backupNewer,
      BackupProblem.memory => l.backupMemory,
      BackupProblem.wrongPassword => l.backupWrongPassword,
      BackupProblem.damaged => l.backupDamaged,
    };

/// The day of a backup, in the app's language.
String backupDate(BuildContext context, int at) =>
    DateFormat.yMMMd(AppLocalizations.of(context)!.localeName)
        .format(DateTime.fromMillisecondsSinceEpoch(at));

/// Explains the backup, asks for a password twice, encrypts everything and
/// lets the person choose where to save the file. Only the encrypted bytes
/// ever leave memory.
Future<void> backUpToFile(BuildContext context, AppController app) async {
  final l = AppLocalizations.of(context)!;
  final typed = await _secretDialog(context, const _BackupPasswordDialog());
  if (typed == null || !context.mounted) return;
  final password = await _nfc(typed);
  if (!context.mounted) return;
  // Letters typed with separate marks count once after NFC.
  if (password.length < minBackupPasswordLength) {
    _tell(context, l.passphraseMinLength(minBackupPasswordLength));
    return;
  }
  final close = showWaitingDialog(context, l.identityEncrypting);
  final Uint8List bytes;
  try {
    bytes = await sealBackup(
      app.identityBackup(),
      password,
      kdf: backupKdfForFiles,
    );
  } on BackupException catch (e) {
    if (context.mounted) _tell(context, _problemText(l, e.problem));
    return;
  } catch (_) {
    if (context.mounted) _tell(context, l.backupSaveFailed);
    return;
  } finally {
    close();
  }
  if (!context.mounted) return;
  final bool? saved;
  try {
    saved = await _channel.invokeMethod<bool>('save', {
      'name': backupFileName(DateTime.now()),
      'bytes': bytes,
    });
  } on PlatformException catch (e) {
    // Written, but what came back was not the same.
    final text = e.message == 'verify'
        ? l.backupVerifyFailed
        : l.backupSaveFailed;
    if (context.mounted) _tell(context, text);
    return;
  }
  // Only once the file was written and read back whole.
  if (saved != true) return;
  await app.backupSaved();
  if (context.mounted) _tell(context, l.backupSaved);
}

/// Lets the person pick a backup file, asks for its password until it fits
/// and, after showing what would change, restores it. Every problem gets
/// its own message and leaves the phone as it was. Returns true if
/// something was restored.
Future<bool> restoreFromFile(BuildContext context, AppController app) async {
  final l = AppLocalizations.of(context)!;
  final Uint8List? bytes;
  try {
    bytes = await _channel.invokeMethod<Uint8List>('open');
  } on PlatformException {
    if (context.mounted) _tell(context, l.backupReadFailed);
    return false;
  }
  if (bytes == null || !context.mounted) return false;
  if (!looksLikeBackup(bytes)) {
    _tell(context, l.backupNotBackup);
    return false;
  }
  String? error;
  IdentityBackup? backup;
  while (backup == null) {
    final typed = await _secretDialog(
      context,
      _OpenPasswordDialog(error: error),
    );
    if (typed == null || !context.mounted) return false;
    final password = await _nfc(typed);
    if (!context.mounted) return false;
    final close = showWaitingDialog(context, l.identityDecrypting);
    try {
      backup = await openBackup(bytes, password);
    } on BackupException catch (e) {
      if (e.problem != BackupProblem.wrongPassword) {
        if (context.mounted) _tell(context, _problemText(l, e.problem));
        return false;
      }
      error = l.backupWrongPassword;
    } catch (_) {
      if (context.mounted) _tell(context, l.backupDamaged);
      return false;
    } finally {
      close();
    }
    if (!context.mounted) return false;
  }
  return confirmAndRestore(context, app, backup);
}

/// Shows what [backup] would change on this phone, restores it if the
/// person agrees and says how it went.
Future<bool> confirmAndRestore(
  BuildContext context,
  AppController app,
  IdentityBackup backup,
) async {
  final l = AppLocalizations.of(context)!;
  final fit = await app.backupFit(backup);
  if (!context.mounted) return false;
  if (fit == BackupFit.blocked) {
    _tell(context, l.backupBlocked);
    return false;
  }
  final date = backupDate(context, backup.createdAt);
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l.backupRestoreTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (fit == BackupFit.replace)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _AvatarSwap(from: app.me.publicKeyHex, backup: backup),
              ),
            Text(
              fit == BackupFit.replace
                  ? l.backupReplaceText(
                      backup.name,
                      l.identityMoveGroups(backup.groups.length),
                      date,
                    )
                  : l.backupMergeText(date),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l.backupRestore),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  // Taken now: on the welcome screen the restore replaces this screen with
  // the main one, and the message shows there.
  final messenger = ScaffoldMessenger.of(context);
  final RestoreResult result;
  try {
    result = await app.restoreBackup(backup);
  } on StateError {
    messenger.showSnackBar(SnackBar(content: Text(l.backupBlocked)));
    return false;
  }
  final waiting = app.groups.any((g) => g.catchingUp);
  messenger.showSnackBar(
    SnackBar(
      duration: const Duration(seconds: 8),
      content: Text(
        [
          waiting ? l.backupRestoredCatchingUp : l.backupRestored,
          if (result.dropped > 0) l.backupDropped(result.dropped),
        ].join('\n'),
      ),
    ),
  );
  return true;
}

/// This phone's avatar, an arrow and the one of the backup that replaces it.
class _AvatarSwap extends StatelessWidget {
  const _AvatarSwap({required this.from, required this.backup});
  final String from;
  final IdentityBackup backup;

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: backupMemberId(backup),
    builder: (context, id) => ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          MemberAvatar(from, size: 48),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Icon(Icons.arrow_forward),
          ),
          if (id.data case final id?)
            MemberAvatar(id, size: 48)
          else
            const SizedBox.square(dimension: 48),
        ],
      ),
    ),
  );
}

void _tell(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

class _BackupPasswordDialog extends StatefulWidget {
  const _BackupPasswordDialog();

  @override
  State<_BackupPasswordDialog> createState() => _BackupPasswordDialogState();
}

class _BackupPasswordDialogState extends State<_BackupPasswordDialog> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  bool _hidden = true;

  String? get _error {
    final l = AppLocalizations.of(context)!;
    final a = _first.text;
    if (a.isNotEmpty && a.length < minBackupPasswordLength) {
      return l.passphraseMinLength(minBackupPasswordLength);
    }
    if (_second.text.isNotEmpty && _second.text != a) {
      return l.passphraseMismatch;
    }
    return null;
  }

  bool get _valid =>
      _first.text.length >= minBackupPasswordLength &&
      _second.text == _first.text;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l.identityBackup),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.backupIntro),
          const SizedBox(height: 12),
          Text(
            l.backupPasswordInfo,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _first,
            autofocus: true,
            obscureText: _hidden,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: l.backupPassword,
              suffixIcon: IconButton(
                tooltip: _hidden ? l.commonShow : l.commonHide,
                icon: Icon(_hidden ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _hidden = !_hidden),
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
          TextField(
            controller: _second,
            obscureText: _hidden,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: l.backupPasswordAgain,
              errorText: _error,
              errorMaxLines: 2,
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
          child: Text(l.backupSave),
        ),
      ],
    );
  }
}

class _OpenPasswordDialog extends StatefulWidget {
  const _OpenPasswordDialog({this.error});

  /// Why the last attempt failed, shown until the person types.
  final String? error;

  @override
  State<_OpenPasswordDialog> createState() => _OpenPasswordDialogState();
}

class _OpenPasswordDialogState extends State<_OpenPasswordDialog> {
  final _password = TextEditingController();
  bool _hidden = true;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l.backupPasswordTitle),
      content: TextField(
        controller: _password,
        autofocus: true,
        obscureText: _hidden,
        autocorrect: false,
        enableSuggestions: false,
        decoration: InputDecoration(
          labelText: l.backupPassword,
          errorText: _password.text.isEmpty ? widget.error : null,
          errorMaxLines: 2,
          suffixIcon: IconButton(
            tooltip: _hidden ? l.commonShow : l.commonHide,
            icon: Icon(_hidden ? Icons.visibility : Icons.visibility_off),
            onPressed: () => setState(() => _hidden = !_hidden),
          ),
        ),
        onChanged: (_) => setState(() {}),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.commonCancel),
        ),
        FilledButton(
          onPressed: _password.text.isEmpty
              ? null
              : () => Navigator.pop(context, _password.text),
          child: Text(l.commonContinue),
        ),
      ],
    );
  }
}
