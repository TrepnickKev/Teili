import 'package:material_ui/material_ui.dart';

import '../core/group_replica.dart';
import '../core/lightning.dart';
import '../core/group_state.dart';
import '../core/invite.dart';
import '../l10n/app_localizations.dart';
import '../state/app_controller.dart';
import '../sync/lan_sync.dart';
import '../sync/nostr_sync.dart';
import 'activity_text.dart' show billSplitText, expenseTitle;
import 'add_expense_screen.dart';
import 'avatar.dart';
import 'bill_search.dart';
import 'categories_screen.dart';
import 'close_route.dart';
import 'earlier_bills_dialog.dart';
import 'format.dart';
import 'group_header.dart';
import 'group_look.dart';
import 'group_statistics.dart';
import 'paste_code_dialog.dart';
import 'payment_screen.dart';
import 'qr_scan_screen.dart';
import 'qr_show_screen.dart';
import 'settle_lightning.dart';

class GroupScreen extends StatelessWidget {
  const GroupScreen({super.key, required this.app, required this.groupId});
  final AppController app;
  final String groupId;

  /// Members a "share earlier bills?" dialog is currently open for.
  static final Set<String> _asking = {};

  /// Groups waiting for the screen on top of them to close before asking.
  static final Set<String> _waiting = {};

  void _askWhenShown(BuildContext context, ModalRoute<Object?> route) {
    final animation = route.secondaryAnimation;
    if (animation == null || !_waiting.add(groupId)) return;
    void listener(AnimationStatus status) {
      if (status != AnimationStatus.dismissed) return;
      animation.removeStatusListener(listener);
      _waiting.remove(groupId);
      if (context.mounted && route.isCurrent) _maybeAskAboutNewcomers(context);
    }

    animation.addStatusListener(listener);
  }

  /// Asks the inviter about newcomers once their join has synced in.
  void _maybeAskAboutNewcomers(BuildContext context) {
    final g = app.group(groupId);
    if (g == null || !context.mounted) return;
    // Not over another screen, such as a bill being added. Asked once the
    // group is shown again.
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      _askWhenShown(context, route);
      return;
    }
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
      final l = AppLocalizations.of(context)!;
      final g = app.group(groupId);
      if (g == null) return const Scaffold(body: SizedBox());
      final s = g.state;
      final joined = s.isActiveMember(app.me.publicKeyHex);
      // Back from a backup, it shows everything but changes nothing until
      // it has caught up, see GroupReplica.catchingUp.
      final canWrite = joined && !g.catchingUp;
      if (canWrite && _asking.isEmpty) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _maybeAskAboutNewcomers(context),
        );
      }
      return DefaultTabController(
        length: 4,
        child: Scaffold(
          body: NestedScrollView(
            headerSliverBuilder: (context, _) => [
              GroupHeader(
                app: app,
                groupId: groupId,
                joined: joined,
                actions: [
                  ValueListenableBuilder(
                    valueListenable: _syncing,
                    builder: (context, syncing, _) => IconButton(
                      tooltip: l.groupSyncNow,
                      icon: syncing.contains(groupId)
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.sync),
                      onPressed: syncing.contains(groupId)
                          ? null
                          : () => _syncNow(context),
                    ),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (v) => switch (v) {
                      'invite' => _invite(context),
                      'payment' => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              PaymentScreen(app: app, groupId: groupId),
                        ),
                      ),
                      'remote' => _remoteSync(context),
                      'code' => _syncWithCode(context),
                      'categories' => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              CategoriesScreen(app: app, groupId: groupId),
                        ),
                      ),
                      'look' => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              GroupLookScreen(app: app, groupId: groupId),
                        ),
                      ),
                      'delete' => _delete(context),
                      'favorite' => app.setFavorite(
                        groupId,
                        !app.isFavorite(groupId),
                      ),
                      _ => null,
                    },
                    itemBuilder: (_) => [
                      if (canWrite)
                        PopupMenuItem(
                          value: 'invite',
                          child: Text(l.groupInvite),
                        ),
                      if (canWrite)
                        PopupMenuItem(
                          value: 'payment',
                          child: Text(l.paymentTitle),
                        ),
                      if (canWrite)
                        PopupMenuItem(value: 'look', child: Text(l.groupLook)),
                      if (canWrite)
                        PopupMenuItem(
                          value: 'categories',
                          child: Text(l.groupCategories),
                        ),
                      if (canWrite)
                        PopupMenuItem(
                          value: 'remote',
                          child: Text(l.groupSyncMode),
                        ),
                      if (joined)
                        PopupMenuItem(
                          value: 'code',
                          child: Text(l.groupSyncWithCode),
                        ),
                      PopupMenuItem(
                        value: 'favorite',
                        child: Text(
                          app.isFavorite(groupId)
                              ? l.groupFavoriteRemove
                              : l.groupFavoriteAdd,
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(l.groupDeleteFromPhone),
                      ),
                    ],
                  ),
                ],
                tabLabels: [
                  l.groupTabBills,
                  l.groupTabBalances,
                  l.groupTabMembers,
                  l.groupTabStats,
                ],
                tabs: [
                  Tab(text: l.groupTabBills),
                  Tab(text: l.groupTabBalances),
                  Tab(text: l.groupTabMembers),
                  Tab(text: l.groupTabStats),
                ],
              ),
            ],
            body: !joined
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(switch (s.refusedTakeover(
                        app.me.publicKeyHex,
                      )) {
                        null => l.groupNotJoinedYet,
                        final e
                            when s.wasTakenOver(
                              e.body['memberId'] as String? ?? '',
                            ) =>
                          l.claimTaken,
                        _ => l.claimCodeInvalid,
                      }, textAlign: TextAlign.center),
                    ),
                  )
                : TabBarView(
                    children: [
                      _Bills(
                        app: app,
                        groupId: groupId,
                        state: s,
                        canWrite: canWrite,
                      ),
                      _Balances(
                        app: app,
                        groupId: groupId,
                        state: s,
                        canWrite: canWrite,
                      ),
                      _Members(
                        app: app,
                        groupId: groupId,
                        state: s,
                        canWrite: canWrite,
                      ),
                      GroupStatistics(state: s),
                    ],
                  ),
          ),
          floatingActionButton: canWrite
              ? Builder(
                  // Below the tab controller, so it follows the tab shown.
                  builder: (context) {
                    final tabs = DefaultTabController.of(context);
                    return ListenableBuilder(
                      listenable: tabs.animation!,
                      builder: (context, _) {
                        final members =
                            tabs.animation!.value.round() == membersTab;
                        return FloatingActionButton(
                          tooltip: members ? l.groupInvite : l.groupAddBill,
                          child: Icon(members ? Icons.person_add : Icons.add),
                          onPressed: () => members
                              ? _invite(context)
                              : Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => AddExpenseScreen(
                                      app: app,
                                      groupId: groupId,
                                    ),
                                  ),
                                ),
                        );
                      },
                    );
                  },
                )
              : null,
        ),
      );
    },
  );

  /// The position of the Members tab, where the + invites someone.
  static const membersTab = 2;

  Future<void> _invite(BuildContext context) async {
    final l = AppLocalizations.of(context)!;
    final g = app.group(groupId)!;
    final invite = await app.createInvite(g);
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QrShowScreen(
          title: l.groupInviteTitle(g.state.name),
          data: invite.encode(),
          link: invite.webLink(),
          explanation: l.groupInviteExplanation,
        ),
      ),
    );
  }

  /// Groups a sync started with the button is running for.
  static final _syncing = ValueNotifier<Set<String>>({});

  /// Syncs with every phone and relay the group can reach, and says how it
  /// went.
  Future<void> _syncNow(BuildContext context) async {
    final l = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final g = app.group(groupId);
    if (g == null) return;
    _syncing.value = {..._syncing.value, groupId};
    try {
      final wifiOnly = g.relays.isEmpty;
      final count = await app.syncNow(g);
      messenger.showSnackBar(
        SnackBar(
          content: Text(switch (count) {
            null when wifiOnly => l.groupSyncNobodyWifiOnly,
            null => l.groupSyncNobody,
            0 => l.groupSyncedNothing,
            final n => l.groupSyncedNew(n),
          }),
        ),
      );
    } finally {
      _syncing.value = {..._syncing.value}..remove(groupId);
    }
  }

  /// Syncs with one member's phone by a code, for when the phones don't
  /// find each other on their own.
  Future<void> _syncWithCode(BuildContext context) async {
    final l = AppLocalizations.of(context)!;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.qr_code),
              title: Text(l.groupShowSyncCode),
              onTap: () => Navigator.pop(context, 'show'),
            ),
            ListTile(
              leading: const Icon(Icons.qr_code_scanner),
              title: Text(l.groupScanSyncCode),
              onTap: () => Navigator.pop(context, 'scan'),
            ),
            ListTile(
              leading: const Icon(Icons.content_paste),
              title: Text(l.groupPasteSyncLink),
              onTap: () => Navigator.pop(context, 'paste'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    if (choice == 'show') {
      final address = await app.ensureListening();
      if (!context.mounted) return;
      if (address == null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.groupConnectWifi)));
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => QrShowScreen(
            title: l.groupSyncCodeTitle,
            data: SyncOffer(groupId: groupId, address: address).encode(),
            explanation: l.groupSyncCodeExplanation,
          ),
        ),
      );
    } else if (choice == 'scan' || choice == 'paste') {
      final text = choice == 'paste'
          ? await showPasteCodeDialog(
              context,
              title: l.groupPasteSyncLinkTitle,
              hint: 'teili://sync?…',
              isValid: (t) => SyncOffer.tryDecode(t) != null,
            )
          : await Navigator.of(context).push<String>(
              MaterialPageRoute(
                builder: (_) => QrScanScreen(title: l.groupScanSyncCodeTitle),
              ),
            );
      if (text == null || !context.mounted) return;
      final offer = SyncOffer.tryDecode(text);
      final addr = offer == null ? null : parseAddress(offer.address);
      if (offer?.groupId != groupId || addr == null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.groupCodeNotForGroup)));
        return;
      }
      String message;
      try {
        final r = await app.syncWith(app.group(groupId)!, addr.$1, addr.$2);
        message = r.received == 0
            ? l.groupSyncedNothing
            : l.groupSyncedNew(r.received);
      } catch (e) {
        message = l.groupSyncFailed('$e');
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    }
  }

  Future<void> _remoteSync(BuildContext context) async {
    final l = AppLocalizations.of(context)!;
    final g = app.group(groupId)!;
    var useRelays = g.state.nostrRelays.isNotEmpty;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          final small = Theme.of(context).textTheme.bodySmall;
          return AlertDialog(
            title: Text(l.groupSyncMode),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(value: true, label: Text(l.syncModeNostr)),
                      ButtonSegment(value: false, label: Text(l.syncModeWlan)),
                    ],
                    selected: {useRelays},
                    onSelectionChanged: (v) =>
                        setState(() => useRelays = v.first),
                  ),
                  const SizedBox(height: 16),
                  if (useRelays) ...[
                    Text(l.syncModeNostrInfo),
                    const SizedBox(height: 8),
                    for (final r
                        in g.state.nostrRelays.isEmpty
                            ? NostrSync.defaultRelays
                            : g.state.nostrRelays)
                      Text(r, style: small),
                  ] else
                    Text(l.syncModeWlanInfo),
                  const SizedBox(height: 8),
                  Text(l.syncModeForEveryone, style: small),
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
                child: Text(l.commonSave),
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
    final l = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.groupDeleteTitle),
        content: Text(l.groupDeleteText),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.commonDelete),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    closeRoute(context);
    await app.deleteGroupLocally(groupId);
  }
}

class _Bills extends StatefulWidget {
  const _Bills({
    required this.app,
    required this.groupId,
    required this.state,
    required this.canWrite,
  });
  final AppController app;
  final String groupId;
  final GroupState state;
  final bool canWrite;

  @override
  State<_Bills> createState() => _BillsState();
}

class _BillsState extends State<_Bills> {
  AppController get app => widget.app;

  /// Ends the wait of a restored group after a clear warning, for this
  /// group only.
  Future<void> _writeAnyway(BuildContext context, GroupReplica g) async {
    final l = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.groupWriteAnywayTitle),
        content: SingleChildScrollView(child: Text(l.groupWriteAnywayText)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.groupWriteAnyway),
          ),
        ],
      ),
    );
    if (ok == true) await app.writeAnyway(g);
  }

  String get groupId => widget.groupId;
  GroupState get state => widget.state;

  /// Whether the search bar is open, and what it filters by.
  bool _searching = false;
  final _query = TextEditingController();
  String? _categoryFilter;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Widget _searchBar(AppLocalizations l) {
    final categories = state.categoriesInUse;
    if (_categoryFilter != null && state.category(_categoryFilter) == null) {
      _categoryFilter = null;
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
      child: Column(
        children: [
          TextField(
            controller: _query,
            autofocus: true,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: l.billsSearchHint,
              suffixIcon: IconButton(
                tooltip: l.billsSearchClose,
                icon: const Icon(Icons.close),
                onPressed: () => setState(() {
                  _searching = false;
                  _query.clear();
                  _categoryFilter = null;
                }),
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (categories.isNotEmpty)
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final c in [null, ...categories])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(c?.name ?? l.billsAllCategories),
                        selected: _categoryFilter == c?.id,
                        onSelected: (_) =>
                            setState(() => _categoryFilter = c?.id),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final all = state.expenses;
    // Back from a backup and not caught up yet, see GroupReplica.catchingUp.
    final g = app.group(groupId);
    final waiting = g == null || !g.catchingUp
        ? null
        : Card(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ListTile(
                  leading: const Icon(Icons.cloud_sync_outlined),
                  title: Text(l.groupCatchingUp),
                ),
                if (g.mayWriteAnyway)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    child: TextButton(
                      onPressed: () => _writeAnyway(context, g),
                      child: Text(l.groupWriteAnyway),
                    ),
                  ),
              ],
            ),
          );
    if (all.isEmpty && waiting == null) {
      return Center(child: Text(l.billsEmpty));
    }
    if (all.isEmpty) {
      return ListView(
        children: [
          waiting!,
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(l.billsEmpty, textAlign: TextAlign.center),
          ),
        ],
      );
    }
    final bills = _searching
        ? all
              .where(
                (e) => billMatches(
                  e,
                  state,
                  l,
                  _query.text,
                  categoryId: _categoryFilter,
                ),
              )
              .toList()
        : all;
    // Bills are sorted newest first, so each day's bills are adjacent.
    final byDay = <DateTime, List<Expense>>{};
    for (final e in bills) {
      final day = DateUtils.dateOnly(safeTime(e.date));
      byDay.putIfAbsent(day, () => []).add(e);
    }
    final range = state.billDateRange();
    final payments = state.payments.length;
    final days = byDay.entries.toList();
    return ListView(
      padding: const EdgeInsets.only(bottom: 88),
      children: [
        ?waiting,
        if (_searching)
          _searchBar(l)
        else
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    [
                      l.billCount(state.bills.length),
                      if (payments > 0) l.paymentCount(payments),
                      if (range != null) formatDateRange(range.$1, range.$2, l),
                    ].join(' · '),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                IconButton(
                  tooltip: l.billsSearch,
                  icon: const Icon(Icons.search),
                  onPressed: () => setState(() => _searching = true),
                ),
              ],
            ),
          ),
        if (bills.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(l.billsNoMatch, textAlign: TextAlign.center),
          ),
        for (var i = 0; i < days.length; i++) ...[
          _DayHeader(days[i].key, first: i == 0),
          for (final e in days[i].value)
            _TimelineRow(
              last: i == days.length - 1 && e == days[i].value.last,
              child: _bill(context, e, l),
            ),
        ],
      ],
    );
  }

  Widget _bill(BuildContext context, Expense e, AppLocalizations l) {
    final paid = e.settlement ? state.paymentKind(e) : null;
    final pair = e.settlement
        ? e.title.isEmpty
              ? l.billSettlementPair(
                  state.members[e.payer]?.name ?? '?',
                  state.members[e.participants.single]?.name ?? '?',
                )
              : l.billSettlementLine(
                  state.members[e.payer]?.name ?? '?',
                  state.members[e.participants.single]?.name ?? '?',
                  expenseTitle(e, state, l),
                )
        : '';
    return ListTile(
      contentPadding: const EdgeInsets.only(right: 16),
      leading: e.settlement
          ? CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
              child: Icon(
                e.title == settledWithLightningTitle
                    ? Icons.bolt
                    : Icons.handshake_outlined,
                color: Theme.of(context).colorScheme.onSecondaryContainer,
              ),
            )
          : MemberAvatar(e.payer),
      title: Text(switch (paid?.kind) {
        null => e.title,
        PaymentKind.settled => l.billSettledUp,
        PaymentKind.partial => l.billPartialPayment,
        PaymentKind.other => l.billPayment,
      }),
      subtitle: Text(
        paid != null
            ? paid.kind == PaymentKind.partial
                  ? l.billLine(
                      pair,
                      l.billStillOpen(
                        formatMoney(paid.open, state.currency, l),
                      ),
                    )
                  : pair
            : [
                l.billPaidBy(state.members[e.payer]?.name ?? '?'),
                billSplitText(e, state, l),
                ?state.categoryOf(e)?.name,
              ].join(' · '),
      ),
      trailing: Text(formatMoney(e.amount, state.currency, l)),
      onTap: !widget.canWrite
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => e.settlement
                    ? PaymentScreen(app: app, groupId: groupId, existing: e)
                    : AddExpenseScreen(app: app, groupId: groupId, existing: e),
              ),
            ),
      onLongPress: !widget.canWrite
          ? null
          : () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text(l.billDeleteTitle(expenseTitle(e, state, l))),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(l.commonCancel),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(l.commonDelete),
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
    final l = AppLocalizations.of(context)!;
    final label = formatDay(day, l);
    final full = formatDate(day, l);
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
    required this.canWrite,
  });
  final AppController app;
  final String groupId;
  final GroupState state;
  final bool canWrite;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    String name(String id) => state.members[id]?.name ?? '?';
    final transfers = state.suggestedTransfers;
    return ListView(
      children: [
        for (final e in state.balances.entries)
          ListTile(
            leading: MemberAvatar(e.key),
            title: Text(name(e.key)),
            subtitle: state.members[e.key]?.managed ?? false
                ? Text(managedByText(state, state.members[e.key]!, l))
                : null,
            trailing: Text(
              formatMoney(e.value, state.currency, l),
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
            transfers.isEmpty ? l.balancesAllSettled : l.balancesToSettle,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        for (final t in transfers) ...[
          ListTile(
            dense: true,
            leading: MemberAvatar(t.from, size: 28),
            title: Text(l.balancesPays(name(t.from), name(t.to))),
            trailing: Text(formatMoney(t.amount, state.currency, l)),
          ),
          if (canWrite)
            Padding(
              padding: const EdgeInsets.only(left: 56, right: 16, bottom: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.handshake_outlined),
                    label: Text(l.balancesPay),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PaymentScreen(
                          app: app,
                          groupId: groupId,
                          transfer: t,
                        ),
                      ),
                    ),
                  ),
                  if (t.from == app.me.publicKeyHex &&
                      state.members[t.to]?.lightningAddress != null)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.bolt, color: Color(0xFFF7931A)),
                      label: Text(l.balancesPayWithLightning),
                      onPressed: () => payWithLightning(
                        context,
                        app,
                        app.group(groupId)!,
                        t: t,
                        target: state.members[t.to]!.lightningAddress!,
                      ),
                    ),
                ],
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
    required this.canWrite,
  });
  final AppController app;
  final String groupId;
  final GroupState state;
  final bool canWrite;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final me = app.me.publicKeyHex;
    return ListView(
      children: [
        for (final m in state.members.values)
          ListTile(
            leading: MemberAvatar(m.id),
            title: Text(m.id == me ? l.membersYou(m.name) : m.name),
            subtitle: Text(
              m.managed
                  ? managedByText(state, m, l)
                  : '${m.left ? '${l.membersLeft} · ' : ''}ID ${m.id.substring(0, 12)}…'
                        '${m.lightningAddress == null ? '' : '\n⚡ ${shortPayTarget(m.lightningAddress!)}'}',
            ),
            isThreeLine: m.lightningAddress != null,
            onTap: canWrite && state.isGuardian(m.id, me)
                ? () => _manage(context, m.id)
                : null,
            trailing: !canWrite || state.earlierBillsWithout(m.id).isEmpty
                ? null
                : IconButton(
                    tooltip: l.membersAddToEarlierBills,
                    icon: const Icon(Icons.playlist_add),
                    onPressed: () =>
                        showEarlierBillsDialog(context, app, groupId, m.id),
                  ),
          ),
        if (canWrite)
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person_add_alt)),
            title: Text(l.membersAddManaged),
            onTap: () => _addManaged(context),
          ),
      ],
    );
  }

  Future<void> _addManaged(BuildContext context) async {
    final l = AppLocalizations.of(context)!;
    final name = await _askName(
      context,
      title: l.membersAddManaged,
      explanation: l.managedAddExplanation,
      confirm: l.managedAdd,
    );
    if (name == null) return;
    await app.addManagedMember(app.group(groupId)!, name);
  }

  Future<String?> _askName(
    BuildContext context, {
    required String title,
    String? explanation,
    String initial = '',
    String? confirm,
  }) async {
    final l = AppLocalizations.of(context)!;
    final controller = TextEditingController(text: initial);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (explanation != null) ...[
              Text(explanation),
              const SizedBox(height: 16),
            ],
            TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: l.managedNameLabel),
              onSubmitted: (_) => Navigator.pop(context, true),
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
            child: Text(confirm ?? l.commonSave),
          ),
        ],
      ),
    );
    final text = controller.text.trim();
    controller.dispose();
    return ok == true && text.isNotEmpty ? text : null;
  }

  /// What a guardian can do for the managed member [memberId].
  Future<void> _manage(BuildContext context, String memberId) async {
    final l = AppLocalizations.of(context)!;
    final m = state.members[memberId]!;
    final lastGuardian = m.guardians.where(state.isActiveMember).length < 2;
    final others = [
      for (final id in m.guardians)
        if (id != app.me.publicKeyHex && state.isActiveMember(id))
          state.members[id]!,
    ];
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.qr_code_2),
              title: Text(l.managedHandOver(m.name)),
              onTap: () => Navigator.pop(context, 'handover'),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(l.managedRename),
              onTap: () => Navigator.pop(context, 'rename'),
            ),
            ListTile(
              leading: const Icon(Icons.group_add_outlined),
              title: Text(l.managedAddGuardian(m.name)),
              onTap: () => Navigator.pop(context, 'guardian'),
            ),
            if (others.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.group_remove_outlined),
                title: Text(l.managedRemoveGuardian(m.name)),
                onTap: () => Navigator.pop(context, 'removeGuardian'),
              ),
            ListTile(
              leading: const Icon(Icons.person_remove_outlined),
              title: Text(l.managedStepDown(m.name)),
              subtitle: lastGuardian
                  ? Text(l.managedLastGuardian(m.name))
                  : null,
              enabled: !lastGuardian,
              onTap: () => Navigator.pop(context, 'stepDown'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    final g = app.group(groupId)!;
    switch (choice) {
      case 'handover':
        final code = await app.offerHandover(g, memberId);
        if (!context.mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => QrShowScreen(
              title: l.managedHandOver(m.name),
              data: code.encode(),
              link: code.webLink(),
              explanation: l.managedHandoverExplanation(m.name),
            ),
          ),
        );
      case 'rename':
        final name = await _askName(
          context,
          title: l.managedRename,
          initial: m.name,
        );
        if (name != null && name != m.name) {
          await app.renameManagedMember(g, memberId, name);
        }
      case 'guardian':
        final candidates = [
          for (final c in state.activeMembers)
            if (!c.managed && !m.guardians.contains(c.id)) c,
        ];
        final picked = await showDialog<String>(
          context: context,
          builder: (context) => SimpleDialog(
            title: Text(l.managedPickGuardian(m.name)),
            children: [
              if (candidates.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(l.managedNoOneToAdd(m.name)),
                ),
              for (final c in candidates)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, c.id),
                  child: Row(
                    children: [
                      MemberAvatar(c.id, size: 32),
                      const SizedBox(width: 16),
                      Expanded(child: Text(c.name)),
                    ],
                  ),
                ),
            ],
          ),
        );
        if (picked != null) await app.addGuardian(g, memberId, picked);
      case 'stepDown':
        await app.stepDownAsGuardian(g, memberId);
      case 'removeGuardian':
        final picked = others.length == 1
            ? others.single
            : await showDialog<Member>(
                context: context,
                builder: (context) => SimpleDialog(
                  title: Text(l.managedPickRemove(m.name)),
                  children: [
                    for (final c in others)
                      SimpleDialogOption(
                        onPressed: () => Navigator.pop(context, c),
                        child: Row(
                          children: [
                            MemberAvatar(c.id, size: 32),
                            const SizedBox(width: 16),
                            Expanded(child: Text(c.name)),
                          ],
                        ),
                      ),
                  ],
                ),
              );
        if (picked == null || !context.mounted) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(l.managedRemoveTitle(picked.name, m.name)),
            content: Text(l.managedRemoveText(picked.name, m.name)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l.commonCancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(l.managedRemoveConfirm),
              ),
            ],
          ),
        );
        if (ok == true) await app.removeGuardian(g, memberId, picked.id);
    }
  }
}

/// "Managed by Alice, Bob" for a member without the app.
String managedByText(GroupState s, Member m, AppLocalizations l) =>
    l.membersManagedBy(
      [
        for (final id in m.guardians)
          if (s.isActiveMember(id)) s.members[id]!.name,
      ].join(', '),
    );
