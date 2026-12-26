import 'package:material_ui/material_ui.dart';

import '../core/group_replica.dart';
import '../core/group_state.dart';
import '../core/invite.dart';
import '../l10n/app_localizations.dart';
import '../state/app_controller.dart';
import '../sync/sync_session.dart' show SyncResult;
import 'about_screen.dart';
import 'avatar.dart';
import 'format.dart';
import 'group_look.dart';
import 'settings_screen.dart';
import 'teili_logo.dart';
import 'group_screen.dart';
import 'identity_screen.dart';
import 'incoming_links.dart';
import 'join_progress.dart';
import 'paste_code_dialog.dart';
import 'qr_scan_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.app});
  final AppController app;

  @override
  Widget build(BuildContext context) => IncomingLinks(
    onLink: (link) => joinWithLink(context, link, ask: true),
    child: ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final l = AppLocalizations.of(context)!;
        final groups = app.groups;
        return Scaffold(
          appBar: AppBar(
            // The logo opens About, as in EmberSpark.
            leading: IconButton(
              tooltip: l.homeAboutTeili,
              padding: const EdgeInsets.all(8),
              icon: const TeiliLogo(size: 40),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
              ),
            ),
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
                padding: const EdgeInsets.only(right: 4),
                child: IconButton(
                  tooltip: l.identityTitle,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => IdentityScreen(app: app),
                    ),
                  ),
                  icon: MemberAvatar(app.me.publicKeyHex, size: 36),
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
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
                  children: [
                    for (final g in groups)
                      Builder(
                        builder: (context) {
                          final s = g.state;
                          final joined = s.isActiveMember(app.me.publicKeyHex);
                          final range = s.billDateRange;
                          final owed = joined
                              ? amountYouOwe(s, app.me.publicKeyHex)
                              : 0;
                          return Card(
                            elevation: 0,
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerLow,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            clipBehavior: Clip.antiAlias,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: InkWell(
                              onTap: () {
                                // Fetch the latest changes while the group opens.
                                app.syncGroupInBackground(g).ignore();
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => GroupScreen(
                                      app: app,
                                      groupId: g.groupId,
                                    ),
                                  ),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    GroupAvatar(
                                      state: s,
                                      picture: app.pictureOf(g.groupId),
                                      size: 52,
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            s.name.isEmpty
                                                ? l.groupJoining
                                                : s.name,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            !joined
                                                ? l.homeWaitingForSync
                                                : '${l.memberCount(s.activeMembers.length)} · '
                                                      '${l.billCount(s.bills.length)}'
                                                      '${range == null ? '' : '\n${formatDateRange(range.$1, range.$2, l)}'}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium
                                                ?.copyWith(
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                          ),
                                          if (joined &&
                                              (s.settledUp || owed > 0))
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                top: 6,
                                              ),
                                              child: s.settledUp
                                                  ? Chip(
                                                      avatar: const Icon(
                                                        Icons.check,
                                                        size: 16,
                                                      ),
                                                      label: Text(
                                                        l.homeSettledUp,
                                                      ),
                                                      visualDensity:
                                                          VisualDensity.compact,
                                                    )
                                                  : _OweChip(
                                                      l.homeYouOwe(
                                                        formatMoney(
                                                          owed,
                                                          s.currency,
                                                          l,
                                                        ),
                                                      ),
                                                      '\u2212${formatMoney(owed, s.currency, l)}',
                                                    ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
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
    ),
  );

  Future<void> _create(BuildContext context) async {
    final l = AppLocalizations.of(context)!;
    final name = TextEditingController();
    final currency = TextEditingController(text: 'EUR');
    var type = GroupType.other;
    GroupColor? color;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(l.homeNewGroup),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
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
              const SizedBox(height: 20),
              GroupTypePicker(
                groupId: '',
                type: type,
                color: color,
                onChanged: (t, c) => setState(() {
                  type = t;
                  color = c;
                }),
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
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    final g = await app.createGroup(
      name.text,
      currency.text.trim().toUpperCase(),
      type: type,
      color: color,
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
            hint: '${Invite.webBase}#…',
            isValid: (t) => Invite.tryDecode(t) != null,
          )
        : await Navigator.of(context).push<String>(
            MaterialPageRoute(
              builder: (_) => QrScanScreen(title: l.homeScanInvite),
            ),
          );
    if (text == null || !context.mounted) return;
    // Scanning a code someone shows you is asking to join already. A link
    // may come from anyone, so Teili asks before sending anything.
    await joinWithLink(context, text, ask: how == 'paste');
  }

  /// Joins from an invite or hand-over link, whether scanned, pasted or
  /// tapped in another app, showing the progress meanwhile. With [ask], an
  /// invite is only used once the person confirms it. A hand-over code
  /// always asks. Only one join runs at a time.
  Future<void> joinWithLink(
    BuildContext context,
    String text, {
    bool ask = false,
  }) async {
    final l = AppLocalizations.of(context)!;
    final ran = await runJoinAlone(() => _joinWithLink(context, text, ask));
    if (!ran && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.joinBusy)));
    }
  }

  Future<void> _joinWithLink(
    BuildContext context,
    String text,
    bool ask,
  ) async {
    final l = AppLocalizations.of(context)!;
    final invite = Invite.tryDecode(text);
    if (invite == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.homeNotAnInvite)));
      return;
    }
    // A link tapped again opens the group instead of joining once more.
    final known = app.group(invite.groupId);
    if (!invite.isHandover &&
        (known?.state.isActiveMember(app.me.publicKeyHex) ?? false)) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => GroupScreen(app: app, groupId: invite.groupId),
        ),
      );
      return;
    }
    var keepName = true;
    if (invite.isHandover) {
      final choice = await _askTakeOver(context, invite);
      if (choice == null || !context.mounted) return;
      keepName = choice;
    } else if (ask && !await _askJoin(context, invite)) {
      return;
    }
    if (!context.mounted) return;
    final GroupReplica g;
    final SyncResult? result;
    final bool waited;
    try {
      ((g, result), waited) = await runWithJoinProgress(
        context,
        invite.groupName,
        (onStep) =>
            app.joinFromInvite(invite, keepName: keepName, onStep: onStep),
        slowText: invite.isHandover ? l.joinSlowHandover : l.joinSlow,
      );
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
    // Whoever went on meanwhile finds the group in the list.
    if (!waited) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GroupScreen(app: app, groupId: g.groupId),
      ),
    );
  }

  /// Asks before joining the group of an invite link.
  Future<bool> _askJoin(BuildContext context, Invite inv) async {
    final l = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.joinAskTitle(inv.groupName)),
        content: Text(l.joinAskText),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.joinAskConfirm),
          ),
        ],
      ),
    );
    return ok == true;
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
}

/// What [me] has to pay others in total in a group, in minor units of its
/// currency. Zero when they owe nothing or are owed money.
int amountYouOwe(GroupState s, String me) {
  final balance = s.balances[me] ?? 0;
  return balance < 0 ? -balance : 0;
}

/// Shows in the group list what you owe, like the settled-up chip but in
/// the warning colours of the theme, so it reads well light and dark.
/// What you owe in a group, such as "You owe 53.60 EUR". Where that would
/// take too much of the row, on a narrow screen or with large text, it
/// shows only "−53.60 EUR", and screen readers still hear the whole text.
class _OweChip extends StatelessWidget {
  const _OweChip(this.text, this.short);
  final String text;
  final String short;

  /// The share of the screen's width the badge may take at most.
  static const maxShare = 0.5;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final style = (Theme.of(context).textTheme.labelLarge ?? const TextStyle())
        .copyWith(color: c.onErrorContainer);
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    // The icon and the chip's padding take about 48 more.
    final fits =
        painter.width + 48 <= MediaQuery.sizeOf(context).width * maxShare;
    painter.dispose();
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Chip(
        avatar: Icon(Icons.arrow_outward, size: 16, color: c.onErrorContainer),
        label: Text(fits ? text : short, style: style),
        backgroundColor: c.errorContainer,
        side: BorderSide.none,
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}
