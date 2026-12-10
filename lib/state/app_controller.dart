import 'package:flutter/foundation.dart';

import '../core/bytes.dart';
import '../core/events.dart';
import '../core/group_replica.dart';
import '../core/group_state.dart';
import '../core/identity.dart';
import '../core/invite.dart';
import '../storage/group_store.dart';
import '../storage/identity_store.dart';
import '../sync/lan_sync.dart';
import '../sync/nostr_sync.dart';
import '../sync/sync_session.dart';

import 'package:cryptography/cryptography.dart';

/// App-wide state: who I am, which groups are on this phone, and the local
/// sync listener. Screens listen to it and call its methods.
class AppController extends ChangeNotifier {
  AppController({IdentityStore? identityStore, GroupStore? groupStore})
    : _identityStore = identityStore ?? const IdentityStore(),
      _groupStore = groupStore ?? GroupStore();

  final NostrSync _nostr = NostrSync();
  final Set<String> _relaySyncRunning = {};
  final Set<String> _relaySyncAgain = {};
  final IdentityStore _identityStore;
  final GroupStore _groupStore;

  late Identity me;
  String displayName = '';
  final Map<String, GroupReplica> _groups = {};
  LanSyncServer? _server;
  String? _localAddress;
  bool ready = false;

  List<GroupReplica> get groups =>
      _groups.values.toList()
        ..sort((a, b) => b.maxLamport.compareTo(a.maxLamport));

  GroupReplica? group(String id) => _groups[id];

  Future<void> init() async {
    me = await _identityStore.loadOrCreate();
    displayName = await _identityStore.displayName() ?? '';
    for (final g in await _groupStore.loadAll()) {
      _groups[g.groupId] = g;
    }
    ready = true;
    notifyListeners();
  }

  Future<void> setDisplayName(String name) async {
    displayName = name.trim();
    await _identityStore.setDisplayName(displayName);
    notifyListeners();
  }

  Future<GroupReplica> createGroup(String name, String currency) async {
    final g = await GroupReplica.found(
      creator: me,
      name: name.trim(),
      creatorName: displayName,
      currency: currency,
    );
    await _commit(g);
    return g;
  }

  Future<void> addExpense(
    GroupReplica g, {
    required String title,
    required int amount,
    required String payer,
    required List<String> participants,
    required DateTime date,
  }) async {
    final id = toHex(SecretKeyData.random(length: 12).bytes);
    await g.append(me, EventType.expenseAdded, {
      'expenseId': id,
      'title': title.trim(),
      'amount': amount,
      'payer': payer,
      'participants': participants,
      'date': date.millisecondsSinceEpoch,
    });
    await _commit(g);
    _pushToRelays(g);
  }

  Future<void> editExpense(
    GroupReplica g,
    String expenseId,
    Map<String, Object?> changes,
  ) async {
    await g.append(me, EventType.expenseEdited, {
      'expenseId': expenseId,
      ...changes,
    });
    await _commit(g);
    _pushToRelays(g);
  }

  Future<void> deleteExpense(GroupReplica g, String expenseId) async {
    await g.append(me, EventType.expenseDeleted, {'expenseId': expenseId});
    await _commit(g);
    _pushToRelays(g);
  }

  /// Members I invited who joined after some bills were added and whom I
  /// have not yet been asked about on this phone.
  List<Member> pendingJoinPrompts(GroupReplica g) {
    final s = g.state;
    return [
      for (final m in s.activeMembers)
        if (m.invitedBy == me.publicKeyHex &&
            !g.handledJoinPrompts.contains('${m.id}@${m.joinLamport}') &&
            s.earlierBillsWithout(m.id).isNotEmpty)
          m,
    ];
  }

  /// Adds [memberId] to the given earlier bills (re-splitting them) and
  /// records that this phone has handled the question for this join.
  Future<void> includeInEarlierBills(
    GroupReplica g,
    String memberId,
    Iterable<String> expenseIds,
  ) async {
    final s = g.state;
    final byId = {for (final e in s.expenses) e.id: e};
    for (final id in expenseIds) {
      final e = byId[id];
      if (e == null || e.participants.contains(memberId)) continue;
      await g.append(me, EventType.expenseEdited, {
        'expenseId': id,
        'participants': [...e.participants, memberId]..sort(),
      });
    }
    await markJoinPromptHandled(g, memberId);
    _pushToRelays(g);
  }

  Future<void> markJoinPromptHandled(GroupReplica g, String memberId) async {
    final m = g.state.members[memberId];
    if (m == null) return;
    g.handledJoinPrompts.add('${m.id}@${m.joinLamport}');
    await _commit(g);
  }

  /// Removes the group from this phone only. Other members keep their copies;
  /// once everyone has deleted it, it no longer exists anywhere.
  Future<void> deleteGroupLocally(String groupId) async {
    _groups.remove(groupId);
    await _groupStore.delete(groupId);
    notifyListeners();
  }

  /// Starts listening for nearby phones (if not already) and returns the
  /// `host:port` to put in QR codes, or null when there is no network.
  Future<String?> ensureListening() async {
    _server ??= await LanSyncServer.start(
      lookup: (id) async => _groups[id],
      onSynced: (g, r) {
        if (r.received > 0) _commit(g);
      },
    );
    final ip = await localIpv4();
    _localAddress = ip == null ? null : '$ip:${_server!.port}';
    return _localAddress;
  }

  Future<void> stopListening() async {
    await _server?.stop();
    _server = null;
  }

  Future<Invite> createInvite(GroupReplica g) async => Invite(
    groupId: g.groupId,
    groupName: g.state.name,
    groupKey: g.groupKey,
    inviter: me.publicKeyHex,
    lamport: g.maxLamport,
    address: await ensureListening(),
    relays: g.state.nostrRelays,
  );

  /// Joins from a scanned invite and, if the inviter is reachable, pulls the
  /// full history right away.
  Future<(GroupReplica, SyncResult?)> joinFromInvite(Invite inv) async {
    var g = _groups[inv.groupId];
    if (g == null || !g.state.isActiveMember(me.publicKeyHex)) {
      g ??= GroupReplica(groupId: inv.groupId, groupKey: inv.groupKey);
      await g.append(me, EventType.memberJoined, {
        'name': displayName,
        'invitedBy': inv.inviter,
      }, minLamport: inv.lamport + 1);
      await _commit(g);
    }
    SyncResult? result;
    final addr = inv.address == null ? null : parseAddress(inv.address!);
    if (addr != null) {
      try {
        result = await syncWith(g, addr.$1, addr.$2);
      } catch (_) {
        // Not reachable now; try the relays, if the group uses them.
      }
    }
    if (result == null && inv.relays.isNotEmpty) {
      try {
        result = await _nostr.sync(g, inv.relays);
        await _commit(g);
      } catch (_) {
        // Offline; the next sync will bring the history.
      }
    }
    return (g, result);
  }

  Future<SyncResult> syncWith(GroupReplica g, String host, int port) async {
    final r = await lanSync(host, port, g);
    await _commit(g);
    return r;
  }

  /// Turns the opt-in Nostr relay sync on (non-empty [relays]) or off for
  /// the whole group. The setting itself syncs to every member.
  Future<void> setNostrRelays(GroupReplica g, List<String> relays) async {
    await g.append(me, EventType.groupSettings, {'nostrRelays': relays});
    await _commit(g);
    _pushToRelays(g);
  }

  /// Fetches from and publishes to the group's relays. No-op when the group
  /// has not opted in.
  Future<SyncResult?> syncViaRelays(GroupReplica g) async {
    final relays = g.state.nostrRelays;
    if (relays.isEmpty) return null;
    if (!_relaySyncRunning.add(g.groupId)) {
      // A sync is running; run once more afterwards to publish new changes.
      _relaySyncAgain.add(g.groupId);
      return null;
    }
    try {
      final r = await _nostr.sync(g, relays);
      if (r.received > 0) await _commit(g);
      return r;
    } finally {
      _relaySyncRunning.remove(g.groupId);
      if (_relaySyncAgain.remove(g.groupId)) _pushToRelays(g);
    }
  }

  void _pushToRelays(GroupReplica g) {
    syncViaRelays(g).catchError((Object _) => null);
  }

  Future<void> _commit(GroupReplica g) async {
    _groups[g.groupId] = g;
    await _groupStore.save(g);
    notifyListeners();
  }

  @override
  void dispose() {
    _server?.stop();
    super.dispose();
  }
}
