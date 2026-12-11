import 'package:material_ui/material_ui.dart';

import '../core/group_state.dart';
import '../core/invite.dart';
import '../state/app_controller.dart';
import '../sync/lan_sync.dart';
import '../sync/nostr_sync.dart';
import 'add_expense_screen.dart';
import 'avatar.dart';
import 'earlier_bills_dialog.dart';
import 'format.dart';
import 'paste_code_dialog.dart';
import 'qr_scan_screen.dart';
import 'qr_show_screen.dart';
import 'settle_lightning.dart';

class GroupScreen extends StatelessWidget {
  const GroupScreen({super.key, required this.app, required this.groupId});
  final AppController app;
  final String groupId;

  /// Members a "share earlier bills?" dialog is currently open for.
  static final Set<String> _asking = {};

  /// Asks the inviter about newcomers once their join has synced in.
  void _maybeAskAboutNewcomers(BuildContext context) {
    final g = app.group(groupId);
    if (g == null || !context.mounted) return;
    for (final m in app.pendingJoinPrompts(g)) {
      if (!_asking.add(m.id)) continue;
      showEarlierBillsDialog(
        context,
        app,
        groupId,
        m.id,
        justJoined: true,
      ).whenComplete(() => _asking.remove(m.id));
      return; // one dialog at a time; the next shows after this one
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: app,
    builder: (context, _) {
      final g = app.group(groupId);
      if (g == null) return const Scaffold(body: SizedBox());
      final s = g.state;
      final joined = s.isActiveMember(app.me.publicKeyHex);
      if (joined && _asking.isEmpty) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _maybeAskAboutNewcomers(context),
        );
      }
      return DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: Text(s.name.isEmpty ? 'Joining…' : s.name),
            actions: [
              IconButton(
                tooltip: 'Sync with a nearby member',
                icon: const Icon(Icons.sync),
                onPressed: () => _syncMenu(context),
              ),
              PopupMenuButton<String>(
                onSelected: (v) => switch (v) {
                  'invite' => _invite(context),
                  'remote' => _remoteSync(context),
                  'delete' => _delete(context),
                  _ => null,
                },
                itemBuilder: (_) => [
                  if (joined)
                    const PopupMenuItem(
                      value: 'invite',
                      child: Text('Invite someone'),
                    ),
                  if (joined)
                    const PopupMenuItem(
                      value: 'remote',
                      child: Text('Sync mode'),
                    ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text('Delete from this phone'),
                  ),
                ],
              ),
            ],
            bottom: const TabBar(
              tabs: [
                Tab(text: 'Bills'),
                Tab(text: 'Balances'),
                Tab(text: 'Members'),
              ],
            ),
          ),
          body: !joined
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'You can see the group after your first sync with a '
                      'member.\nTap the sync button, then scan or paste their '
                      'sync code.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : TabBarView(
                  children: [
                    _Bills(app: app, groupId: groupId, state: s),
                    _Balances(app: app, groupId: groupId, state: s),
                    _Members(app: app, groupId: groupId, state: s),
                  ],
                ),
          floatingActionButton: joined
              ? FloatingActionButton(
                  tooltip: 'Add bill',
                  child: const Icon(Icons.add),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          AddExpenseScreen(app: app, groupId: groupId),
                    ),
                  ),
                )
              : null,
        ),
      );
    },
  );

  Future<void> _invite(BuildContext context) async {
    final g = app.group(groupId)!;
    final invite = await app.createInvite(g);
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QrShowScreen(
          title: 'Invite to ${g.state.name}',
          data: invite.encode(),
          explanation:
              'Let the new member scan this in Tabkin, or copy the link and '
              'send it to them to paste. Anyone with this '
              'code can join, so only share it with people you invite.\n\n'
              'On the same Wi-Fi, their phone fetches all bills right away.',
        ),
      ),
    );
  }

  Future<void> _syncMenu(BuildContext context) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.qr_code),
              title: const Text('Show my sync code'),
              onTap: () => Navigator.pop(context, 'show'),
            ),
            ListTile(
              leading: const Icon(Icons.qr_code_scanner),
              title: const Text('Scan a member\'s sync code'),
              onTap: () => Navigator.pop(context, 'scan'),
            ),
            ListTile(
              leading: const Icon(Icons.content_paste),
              title: const Text('Paste a member\'s sync link'),
              onTap: () => Navigator.pop(context, 'paste'),
            ),
            if (app.group(groupId)!.state.nostrRelays.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.cloud_sync),
                title: const Text('Sync via Nostr relays'),
                onTap: () => Navigator.pop(context, 'relays'),
              ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    if (choice == 'relays') {
      String message;
      try {
        final r = await app.syncViaRelays(app.group(groupId)!);
        message = r == null
            ? 'Relay sync is off for this group (WLAN Only)'
            : 'Synced: sent ${r.sent}, received ${r.received}';
      } catch (e) {
        message = 'Relay sync failed: $e';
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } else if (choice == 'show') {
      final address = await app.ensureListening();
      if (!context.mounted) return;
      if (address == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Connect to Wi-Fi to sync nearby')),
        );
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => QrShowScreen(
            title: 'Sync code',
            data: SyncOffer(groupId: groupId, address: address).encode(),
            explanation:
                'Another member on the same Wi-Fi scans this to exchange '
                'all new bills both ways.',
          ),
        ),
      );
    } else if (choice == 'scan' || choice == 'paste') {
      final text = choice == 'paste'
          ? await showPasteCodeDialog(
              context,
              title: 'Paste sync link',
              hint: 'tabkin://sync?…',
              isValid: (t) => SyncOffer.tryDecode(t) != null,
            )
          : await Navigator.of(context).push<String>(
              MaterialPageRoute(
                builder: (_) => const QrScanScreen(title: 'Scan sync code'),
              ),
            );
      if (text == null || !context.mounted) return;
      final offer = SyncOffer.tryDecode(text);
      final addr = offer == null ? null : parseAddress(offer.address);
      if (offer?.groupId != groupId || addr == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('That code is not for this group')),
        );
        return;
      }
      String message;
      try {
        final r = await app.syncWith(app.group(groupId)!, addr.$1, addr.$2);
        message = 'Synced: sent ${r.sent}, received ${r.received}';
      } catch (e) {
        message = 'Sync failed: $e';
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    }
  }

  Future<void> _remoteSync(BuildContext context) async {
    final g = app.group(groupId)!;
    var useRelays = g.state.nostrRelays.isNotEmpty;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          final small = Theme.of(context).textTheme.bodySmall;
          return AlertDialog(
            title: const Text('Sync mode'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('Nostr Relay')),
                      ButtonSegment(value: false, label: Text('WLAN Only')),
                    ],
                    selected: {useRelays},
                    onSelectionChanged: (v) =>
                        setState(() => useRelays = v.first),
                  ),
                  const SizedBox(height: 16),
                  if (useRelays) ...[
                    const Text(
                      'Members stay up to date wherever they are. Public '
                      'Nostr relays pass the changes on. They only store '
                      'encrypted entries that expire after 90 days, and they '
                      'cannot read them.',
                    ),
                    const SizedBox(height: 8),
                    for (final r
                        in g.state.nostrRelays.isEmpty
                            ? NostrSync.defaultRelays
                            : g.state.nostrRelays)
                      Text(r, style: small),
                  ] else
                    const Text(
                      'Nothing leaves your Wi-Fi, but phones only sync when '
                      'two members have Tabkin open on the same network at '
                      'the same time. Bills added on the go show up later, '
                      'new members see nothing until they meet someone from '
                      'the group, and there are no notifications while the '
                      'app is closed.',
                    ),
                  const SizedBox(height: 8),
                  Text(
                    'This changes the setting for every member of the group.',
                    style: small,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true) return;
    if (useRelays == g.state.nostrRelays.isNotEmpty) return;
    await app.setNostrRelays(
      g,
      useRelays ? List.of(NostrSync.defaultRelays) : const [],
    );
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete from this phone?'),
        content: const Text(
          'The group and all its bills are removed from this phone. Other '
          'members keep their copies. Once everyone deletes it, it is gone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    Navigator.of(context).pop();
    await app.deleteGroupLocally(groupId);
  }
}

class _Bills extends StatelessWidget {
  const _Bills({required this.app, required this.groupId, required this.state});
  final AppController app;
  final String groupId;
  final GroupState state;

  @override
  Widget build(BuildContext context) {
    final bills = state.expenses;
    if (bills.isEmpty) {
      return const Center(child: Text('No bills yet. Tap + to add one.'));
    }
    // Bills are sorted newest first, so each day's bills are adjacent.
    final byDay = <DateTime, List<Expense>>{};
    for (final e in bills) {
      final day = DateUtils.dateOnly(
        DateTime.fromMillisecondsSinceEpoch(e.date),
      );
      byDay.putIfAbsent(day, () => []).add(e);
    }
    final range = state.billDateRange!;
    final days = byDay.entries.toList();
    return ListView(
      padding: const EdgeInsets.only(bottom: 88),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Text(
            '${bills.length} bills · ${formatDateRange(range.$1, range.$2)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        for (var i = 0; i < days.length; i++) ...[
          _DayHeader(days[i].key, first: i == 0),
          for (final e in days[i].value)
            _TimelineRow(
              last: i == days.length - 1 && e == days[i].value.last,
              child: _bill(context, e),
            ),
        ],
      ],
    );
  }

  Widget _bill(BuildContext context, Expense e) => ListTile(
    contentPadding: const EdgeInsets.only(right: 16),
    leading: MemberAvatar(e.payer),
    title: Text(e.title),
    subtitle: Text(
      e.settlement
          ? '${state.members[e.payer]?.name ?? '?'} paid '
                '${state.members[e.participants.single]?.name ?? '?'}'
          : 'Paid by ${state.members[e.payer]?.name ?? '?'} · '
                '${e.percentages == null ? 'split ${e.participants.length} ways' : 'split by percentage'}',
    ),
    trailing: Text(formatMoney(e.amount, state.currency)),
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            AddExpenseScreen(app: app, groupId: groupId, existing: e),
      ),
    ),
    onLongPress: () async {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Delete "${e.title}"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (ok == true) {
        await app.deleteExpense(app.group(groupId)!, e.id);
      }
    },
  );
}

const _gutter = 40.0;

/// A day on the bills timeline: a dot on the line and the date.
class _DayHeader extends StatelessWidget {
  const _DayHeader(this.day, {required this.first});
  final DateTime day;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final line = color.withValues(alpha: 0.3);
    final label = formatDay(day);
    final full = formatDate(day);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: _gutter,
            child: Column(
              children: [
                // The line starts at the newest day's dot.
                Expanded(
                  child: Container(width: 2, color: first ? null : line),
                ),
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                Expanded(child: Container(width: 2, color: line)),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 16, 16, 8),
              child: Text(
                full.startsWith(label) ? full : '$label · $full',
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(color: color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A bill on the timeline, with the line running down its left side.
class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.child, required this.last});
  final Widget child;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: _gutter,
            child: Align(
              alignment: Alignment.topCenter,
              child: Container(
                width: 2,
                height: last ? 28 : double.infinity,
                color: color.withValues(alpha: 0.3),
              ),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _Balances extends StatelessWidget {
  const _Balances({
    required this.app,
    required this.groupId,
    required this.state,
  });
  final AppController app;
  final String groupId;
  final GroupState state;

  @override
  Widget build(BuildContext context) {
    String name(String id) => state.members[id]?.name ?? '?';
    final transfers = state.suggestedTransfers;
    return ListView(
      children: [
        for (final e in state.balances.entries)
          ListTile(
            leading: MemberAvatar(e.key),
            title: Text(name(e.key)),
            trailing: Text(
              formatMoney(e.value, state.currency),
              style: TextStyle(
                color: e.value < 0
                    ? Colors.red
                    : e.value > 0
                    ? Colors.green
                    : null,
              ),
            ),
          ),
        const Divider(),
        ListTile(
          title: Text(
            transfers.isEmpty ? 'All settled up' : 'To settle up',
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        for (final t in transfers) ...[
          ListTile(
            dense: true,
            leading: MemberAvatar(t.from, size: 28),
            title: Text('${name(t.from)} pays ${name(t.to)}'),
            trailing: Text(formatMoney(t.amount, state.currency)),
          ),
          if (t.from == app.me.publicKeyHex &&
              state.members[t.to]?.lightningAddress != null)
            Padding(
              padding: const EdgeInsets.only(left: 56, bottom: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.bolt, color: Color(0xFFF7931A)),
                  label: const Text('Pay with Lightning'),
                  onPressed: () => payWithLightning(
                    context,
                    app,
                    app.group(groupId)!,
                    t: t,
                    address: state.members[t.to]!.lightningAddress!,
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _Members extends StatelessWidget {
  const _Members({
    required this.app,
    required this.groupId,
    required this.state,
  });
  final AppController app;
  final String groupId;
  final GroupState state;

  @override
  Widget build(BuildContext context) {
    final me = app.me.publicKeyHex;
    return ListView(
      children: [
        for (final m in state.members.values)
          ListTile(
            leading: MemberAvatar(m.id),
            title: Text(m.id == me ? '${m.name} (you)' : m.name),
            subtitle: Text(
              '${m.left ? 'Left · ' : ''}ID ${m.id.substring(0, 12)}…'
              '${m.lightningAddress == null ? '' : '\n⚡ ${m.lightningAddress}'}',
            ),
            isThreeLine: m.lightningAddress != null,
            trailing: state.earlierBillsWithout(m.id).isEmpty
                ? null
                : IconButton(
                    tooltip: 'Add to earlier bills',
                    icon: const Icon(Icons.playlist_add),
                    onPressed: () =>
                        showEarlierBillsDialog(context, app, groupId, m.id),
                  ),
          ),
      ],
    );
  }
}
