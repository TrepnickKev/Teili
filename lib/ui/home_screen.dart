import 'package:material_ui/material_ui.dart';

import '../core/group_replica.dart';
import '../core/invite.dart';
import '../l10n/app_localizations.dart';
import '../state/app_controller.dart';
import '../sync/sync_session.dart' show SyncResult;
import 'avatar.dart';
import 'format.dart';
import 'settings_screen.dart';
import 'group_screen.dart';
import 'paste_code_dialog.dart';
import 'qr_scan_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.app});
  final AppController app;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: app,
    builder: (context, _) {
      final l = AppLocalizations.of(context)!;
      final groups = app.groups;
      return Scaffold(
        appBar: AppBar(
          title: const Text('Teili'),
          actions: [
            IconButton(
              tooltip: l.homeJoinGroup,
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: () => _join(context),
            ),
            IconButton(
              tooltip: l.homeSettings,
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SettingsScreen(app: app),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: () => _editName(context),
                child: MemberAvatar(app.me.publicKeyHex, size: 36),
              ),
            ),
          ],
        ),
        body: groups.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(l.homeEmpty, textAlign: TextAlign.center),
                ),
              )
            : ListView(
                children: [
                  for (final g in groups)
                    Builder(
                      builder: (context) {
                        final s = g.state;
                        final joined = s.isActiveMember(app.me.publicKeyHex);
                        final range = s.billDateRange;
                        return ListTile(
                          leading: const Icon(Icons.group),
                          trailing: joined && s.settledUp
                              ? Chip(
                                  avatar: const Icon(Icons.check, size: 16),
                                  label: Text(l.homeSettledUp),
                                  visualDensity: VisualDensity.compact,
                                )
                              : null,
                          title: Text(s.name.isEmpty ? l.groupJoining : s.name),
                          isThreeLine: joined && range != null,
                          subtitle: Text(
                            !joined
                                ? l.homeWaitingForSync
                                : '${l.memberCount(s.activeMembers.length)} · '
                                      '${l.billCount(s.bills.length)}'
                                      '${range == null ? '' : '\n${formatDateRange(range.$1, range.$2, l)}'}',
                          ),
                          onTap: () {
                            // Fetch the latest changes while the group opens.
                            app.syncGroupInBackground(g).ignore();
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    GroupScreen(app: app, groupId: g.groupId),
                              ),
                            );
                          },
                        );
                      },
                    ),
                ],
              ),
        floatingActionButton: FloatingActionButton.extended(
          icon: const Icon(Icons.add),
          label: Text(l.homeNewGroup),
          onPressed: () => _create(context),
        ),
      );
    },
  );

  Future<void> _create(BuildContext context) async {
    final l = AppLocalizations.of(context)!;
    final name = TextEditingController();
    final currency = TextEditingController(text: 'EUR');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.homeNewGroup),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              decoration: InputDecoration(labelText: l.homeGroupNameLabel),
            ),
            TextField(
              controller: currency,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(labelText: l.homeCurrencyLabel),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.commonCreate),
          ),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    final g = await app.createGroup(
      name.text,
      currency.text.trim().toUpperCase(),
    );
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GroupScreen(app: app, groupId: g.groupId),
      ),
    );
  }

  Future<void> _join(BuildContext context) async {
    final l = AppLocalizations.of(context)!;
    final how = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.qr_code_scanner),
              title: Text(l.homeScanInviteQr),
              onTap: () => Navigator.pop(context, 'scan'),
            ),
            ListTile(
              leading: const Icon(Icons.content_paste),
              title: Text(l.homePasteInviteLink),
              onTap: () => Navigator.pop(context, 'paste'),
            ),
          ],
        ),
      ),
    );
    if (how == null || !context.mounted) return;
    final text = how == 'paste'
        ? await showPasteCodeDialog(
            context,
            title: l.homePasteInviteLink,
            hint: 'teili://invite?d=…',
            isValid: (t) => Invite.tryDecode(t) != null,
          )
        : await Navigator.of(context).push<String>(
            MaterialPageRoute(
              builder: (_) => QrScanScreen(title: l.homeScanInvite),
            ),
          );
    if (text == null || !context.mounted) return;
    final invite = Invite.tryDecode(text);
    if (invite == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.homeNotAnInvite)));
      return;
    }
    var keepName = true;
    if (invite.isHandover) {
      final choice = await _askTakeOver(context, invite);
      if (choice == null || !context.mounted) return;
      keepName = choice;
    }
    final GroupReplica g;
    final SyncResult? result;
    try {
      (g, result) = await app.joinFromInvite(invite, keepName: keepName);
    } on HandoverRefused catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.outcome == HandoverOutcome.taken
                ? l.claimTaken
                : l.claimCodeInvalid,
          ),
        ),
      );
      return;
    }
    if (!context.mounted) return;
    final tookOver = g.state.isActiveMember(app.me.publicKeyHex);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          invite.isHandover
              ? tookOver
                    ? l.claimDone(invite.managedName ?? '')
                    : l.claimPending
              : result == null
              ? l.homeJoinedWaiting
              : l.homeJoinedSynced(result.received),
        ),
      ),
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GroupScreen(app: app, groupId: g.groupId),
      ),
    );
  }

  /// Asks before taking over a managed member from a hand-over code.
  /// Returns whether to keep their name, or null to cancel.
  Future<bool?> _askTakeOver(BuildContext context, Invite inv) async {
    final l = AppLocalizations.of(context)!;
    final name = inv.managedName ?? '';
    // Also someone who left: their old bills must stay their own.
    if (app
            .group(inv.groupId)
            ?.state
            .members
            .containsKey(app.me.publicKeyHex) ??
        false) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.claimAlreadyMember)));
      return null;
    }
    var keepName = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(l.claimTitle(name)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.claimExplanation(inv.groupName, name)),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.claimKeepName(name)),
                value: keepName,
                onChanged: (v) => setState(() => keepName = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l.commonCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l.claimConfirm),
            ),
          ],
        ),
      ),
    );
    return ok == true ? keepName : null;
  }

  Future<void> _editName(BuildContext context) async {
    final l = AppLocalizations.of(context)!;
    final c = TextEditingController(text: app.displayName);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.homeYourName),
        content: TextField(controller: c, autofocus: true),
        actions: [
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
}
