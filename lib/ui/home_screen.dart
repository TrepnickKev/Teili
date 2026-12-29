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
              if (groups.length > 1)
                PopupMenuButton<GroupOrder>(
                  tooltip: l.homeSortGroups,
                  icon: const Icon(Icons.sort),
                  initialValue: app.groupOrder,
                  onSelected: app.setGroupOrder,
                  itemBuilder: (_) => [
                    for (final (order, label) in [
                      (GroupOrder.latest, l.homeSortLatest),
                      (GroupOrder.name, l.homeSortName),
                      (GroupOrder.favorites, l.homeSortFavorites),
                    ])
                      CheckedPopupMenuItem(
                        value: order,
                        checked: app.groupOrder == order,
                        child: Text(label),
                      ),
                  ],
                ),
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
                          final owed = joined
                              ? amountYouOwe(s, app.me.publicKeyHex)
                              : 0;
                          return _GroupCard(
                            app: app,
                            group: g,
                            joined: joined,
                            owed: owed,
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
    String? icon;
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
                // The automatic icon follows the name as it is typed.
                onChanged: (_) => setState(() {}),
              ),
              TextField(
                controller: currency,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(labelText: l.homeCurrencyLabel),
              ),
              const SizedBox(height: 20),
              GroupLookPicker(
                groupId: '',
                name: name.text,
                icon: icon,
                color: color,
                onChanged: (i, c) => setState(() {
                  icon = i;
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
      icon: icon,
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
    } on CatchingUpException {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.joinCatchingUp)));
      return;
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
/// One group in the list, on its colour. Without a picture, the icon of its
/// kind stands large and faint at the end of the card. With one, the
/// picture shows as a badge at the start.
class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.app,
    required this.group,
    required this.joined,
    required this.owed,
  });

  final AppController app;
  final GroupReplica group;
  final bool joined;
  final int owed;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final s = group.state;
    final range = s.billDateRange();
    final favorite = app.isFavorite(group.groupId);
    // The group's picture fills the card under a dark shade, in place of
    // the icon of its kind, once it has arrived.
    final picture = app.pictureOf(group.groupId);
    final tint = picture == null
        ? GroupTint.ofContext(context, s.color)
        : GroupTint.onPicture(s.color);
    final fg = tint.onTint;
    return Card(
      elevation: 0,
      color: tint.faded,
      margin: const EdgeInsets.symmetric(vertical: 5),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      // The tint fades out towards the end of the card.
      child: Ink(
        decoration: BoxDecoration(
          gradient: tint.fade(
            begin: AlignmentDirectional.centerStart,
            end: AlignmentDirectional.centerEnd,
          ),
        ),
        child: Stack(
          children: [
            if (picture != null) ...[
              Positioned.fill(
                child: LayoutBuilder(
                  // Decoded at the size of the card, and kept in the image
                  // cache, so the list scrolls smoothly.
                  builder: (context, box) => Image.memory(
                    picture,
                    fit: BoxFit.cover,
                    cacheWidth:
                        (box.maxWidth * MediaQuery.devicePixelRatioOf(context))
                            .round(),
                    excludeFromSemantics: true,
                    gaplessPlayback: true,
                  ),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.centerStart,
                      end: AlignmentDirectional.centerEnd,
                      colors: GroupTint.pictureShade,
                    ),
                  ),
                ),
              ),
            ] else
              PositionedDirectional(
                end: -12,
                bottom: -30,
                child: GroupMark(icon: s.icon, size: 124, color: tint.mark),
              ),
            Material(
              type: MaterialType.transparency,
              // Screen readers name what the long press does.
              child: Semantics(
                onLongPressHint: favorite
                    ? l.groupFavoriteRemove
                    : l.groupFavoriteAdd,
                child: InkWell(
                  // A long press marks the group as a favorite on this phone,
                  // or takes the mark away.
                  onLongPress: () {
                    final add = !favorite;
                    app.setFavorite(group.groupId, add).ignore();
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text(
                            add ? l.groupFavoriteAdded : l.groupFavoriteRemoved,
                          ),
                        ),
                      );
                  },
                  onTap: () {
                    // Fetch the latest changes while the group opens.
                    app.syncGroupInBackground(group).ignore();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            GroupScreen(app: app, groupId: group.groupId),
                      ),
                    );
                  },
                  child: SizedBox(
                    height: cardHeight(context),
                    child: Padding(
                      // Room at the end for the large icon, so nothing covers it.
                      padding: EdgeInsetsDirectional.fromSTEB(
                        16,
                        12,
                        picture == null ? 80 : 16,
                        12,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    // A small star before the name, so it
                                    // covers neither the icon nor the picture.
                                    if (favorite) ...[
                                      Icon(
                                        Icons.star_rounded,
                                        size: 18,
                                        color: fg,
                                        semanticLabel: l.groupFavorite,
                                      ),
                                      const SizedBox(width: 4),
                                    ],
                                    Expanded(
                                      child: Text(
                                        s.name.isEmpty
                                            ? l.groupJoining
                                            : s.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                              color: fg,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                // The dates get a line of their own, so a range
                                // over two months or years stays whole.
                                for (final line in [
                                  if (!joined)
                                    l.homeWaitingForSync
                                  else ...[
                                    '${l.memberCount(s.activeMembers.length)} · '
                                        '${l.billCount(s.bills.length)}',
                                    if (range != null)
                                      formatDateRange(range.$1, range.$2, l),
                                  ],
                                ])
                                  Text(
                                    line,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: fg.withValues(alpha: 0.8),
                                    ),
                                  ),
                                if (joined && (s.settledUp || owed > 0)) ...[
                                  const SizedBox(height: 6),
                                  s.settledUp
                                      ? _BalancePill(
                                          label: l.homeSettledUp,
                                          fg: fg,
                                          background: tint.tile,
                                          trailing: Icon(
                                            Icons.check_circle,
                                            size: 16,
                                            color: tint.settled,
                                          ),
                                        )
                                      : _BalancePill(
                                          label: l.groupStatYouOwe,
                                          value: formatMoney(
                                            owed,
                                            s.currency,
                                            l,
                                          ),
                                          fg: fg,
                                          valueColor: tint.owe,
                                          background: tint.oweTile,
                                        ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The same height for every card: the name, the counts, the dates and
  /// the balance, whose room cards without them leave empty, growing with
  /// the text size so nothing is cut off.
  static double cardHeight(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final text = Theme.of(context).textTheme;
    double line(TextStyle? style) =>
        scaler.scale(style?.fontSize ?? 14) * (style?.height ?? 1.43);
    return 24 +
        line(text.titleMedium) +
        2 +
        2 * line(text.bodyMedium) +
        6 +
        _BalancePill.height(context) +
        4;
  }
}

/// The balance of a group on its card, one slim line on a faint frame like
/// the tiles in the group header, as "You owe 42.82 EUR" or "Settled up"
/// with a tick.
class _BalancePill extends StatelessWidget {
  const _BalancePill({
    required this.label,
    required this.fg,
    required this.background,
    this.value,
    this.valueColor,
    this.trailing,
  });

  final String label;
  final String? value;
  final Color fg;
  final Color? valueColor;
  final Color background;
  final Widget? trailing;

  static const _padV = 3.0;

  static double height(BuildContext context) {
    final style = Theme.of(context).textTheme.labelLarge;
    return MediaQuery.textScalerOf(context).scale(style?.fontSize ?? 14) *
            (style?.height ?? 1.43) +
        2 * _padV;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      label: value == null ? label : '$label, $value',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: _padV),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(8),
        ),
        // Shrinks as a whole rather than cutting the amount, which only
        // happens with very large text.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                maxLines: 1,
                style: text.labelLarge?.copyWith(
                  color: fg.withValues(alpha: 0.85),
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (value case final v?) ...[
                const SizedBox(width: 6),
                Text(
                  v,
                  maxLines: 1,
                  style: text.labelLarge?.copyWith(
                    color: valueColor ?? fg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              if (trailing case final t?) ...[const SizedBox(width: 6), t],
            ],
          ),
        ),
      ),
    );
  }
}
