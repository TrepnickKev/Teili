import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

import '../core/bytes.dart';
import '../core/events.dart';
import '../core/group_replica.dart';
import '../core/group_state.dart';
import '../core/identity.dart';
import '../core/identity_backup.dart';
import '../core/identity_move.dart';
import '../core/invite.dart';
import '../core/lightning.dart';
import '../core/split.dart';
import '../storage/group_store.dart';
import '../storage/identity_store.dart';
import '../storage/settings_store.dart';
import '../sync/lan_discovery.dart';
import '../sync/lan_sync.dart';
import '../sync/nostr_sync.dart';
import '../sync/sync_session.dart';

import 'package:cryptography/cryptography.dart';

/// The stored title of a payment recorded by [AppController.recordSettlement].
/// It travels to other members as is; screens show it translated.
const settledWithLightningTitle = 'Settled up with Lightning';

/// The keys of a bill's event that say how it is split. Exact amounts and
/// shares also carry the nearest percentages, which older versions of
/// Teili understand. Unused keys are null, so an edit also clears
/// a split the bill had before.
Map<String, Object?> splitBody({
  Map<String, int>? percentages,
  Map<String, int>? exactAmounts,
  Map<String, int>? weights,
}) {
  final parts = exactAmounts ?? weights;
  return {
    'percentages': parts == null ? percentages : approximatePercentages(parts),
    'amounts': exactAmounts,
    'shares': weights,
  };
}

/// What joining from an invite is doing, for the progress shown meanwhile.
enum JoinStep {
  /// Syncing with the inviter's phone on the same network.
  nearby,

  /// Fetching the group's history from its Nostr relays.
  relays,
}

/// What became of a scanned hand-over code.
enum HandoverOutcome {
  /// This phone took over the place.
  done,

  /// Not decided yet, because the group's history has not arrived.
  pending,

  /// Someone else took over the place first.
  taken,

  /// The code was replaced by a newer one or its guardian stepped down.
  invalid,
}

/// Judges a takeover by [me] from [inv] on what this phone knows. Without
/// the group's history ([synced] false) a refused claim may only be early.
HandoverOutcome handoverOutcome(
  GroupState s,
  Invite inv,
  String me, {
  required bool synced,
}) {
  if (s.isActiveMember(me)) return HandoverOutcome.done;
  if (s.wasTakenOver(inv.managedId ?? '')) return HandoverOutcome.taken;
  return synced ? HandoverOutcome.invalid : HandoverOutcome.pending;
}

/// Thrown by [AppController.joinFromInvite] when a hand-over did not work.
class HandoverRefused implements Exception {
  const HandoverRefused(this.outcome);
  final HandoverOutcome outcome;
}

/// App-wide state: who I am, which groups are on this phone, and the local
/// sync listener. Screens listen to it and call its methods.
class AppController extends ChangeNotifier {
  AppController({
    IdentityStore? identityStore,
    GroupStore? groupStore,
    SettingsStore? settingsStore,
    this.backgroundSync = true,
    NostrSync? nostr,
  }) : _identityStore = identityStore ?? const IdentityStore(),
       _groupStore = groupStore ?? GroupStore(),
       _settings = settingsStore ?? SettingsStore(),
       _nostr = nostr ?? NostrSync();

  /// The background picture of [groupId], once it is on this phone. Null
  /// while the group has none or it has not arrived yet.
  Uint8List? pictureOf(String groupId) => _groups[groupId]?.picture;

  /// Makes [bytes], already made small (see [maxPictureBytes]), the
  /// background picture of [groupId] for every member.
  Future<void> setPicture(String groupId, Uint8List bytes) async {
    final g = _groups[groupId];
    if (g == null) return;
    await g.setPicture(me, bytes);
    await _commit(g);
    _pushChanges(g);
  }

  /// Removes the background picture of [groupId] for every member.
  Future<void> removePicture(String groupId) async {
    final g = _groups[groupId];
    if (g == null || g.state.picture == null) return;
    await g.append(me, EventType.groupPictureRemoved, {});
    await _commit(g);
    _pushChanges(g);
  }

  /// Sets the icon and colour of [g] for every member. Null means the
  /// automatic one.
  Future<void> styleGroup(
    GroupReplica g,
    String? icon,
    GroupColor? color,
  ) async {
    final s = g.state;
    final changed = [
      if (s.pickedIcon != icon) GroupState.styleIcon,
      if (s.pickedColor != color) GroupState.styleColor,
    ];
    if (changed.isEmpty) return;
    // The whole look, so that 0.6.0 keeps the colour, and what changed, so
    // that a change on another phone at the same time stays.
    await g.append(me, EventType.groupStyled, {
      'icon': ?icon,
      'color': ?color?.name,
      'changed': changed,
    });
    await _commit(g);
    _pushChanges(g);
  }

  /// Whether groups sync with nearby phones and the relays on their own.
  /// Tests turn it off, so nothing writes to their folder after they end.
  bool backgroundSync;

  final NostrSync _nostr;

  /// The sync round running per group, see [_syncPass].
  final Map<String, _SyncPass> _syncRunning = {};
  final Set<String> _syncAgain = {};
  Timer? _syncTimer;
  AppLifecycleListener? _lifecycle;
  bool _syncingAll = false;
  bool _syncAllAgain = false;
  late final LanDiscovery _discovery = LanDiscovery(
    // A phone showed up on the Wi-Fi: try it now rather than in 30 seconds.
    onFound: (_) => unawaited(syncAllInBackground()),
  );

  /// Port the app listens on for nearby phones. Fixed, so a phone's address
  /// stays the same across restarts and others can reconnect without a QR.
  static const preferredPort = 47321;

  /// How often groups sync in the background while the app is open.
  static const syncInterval = Duration(seconds: 30);
  final IdentityStore _identityStore;
  final GroupStore _groupStore;
  final SettingsStore _settings;

  late Identity me;
  String displayName = '';
  final Map<String, GroupReplica> _groups = {};

  /// Groups deleted on this phone while the app runs. A sync that was
  /// already under way must not bring them back.
  final Set<String> _deleted = {};

  /// LAN hello tag per group id (see [lanTagFor]).
  final Map<String, String> _lanTags = {};
  LanSyncServer? _server;
  Future<LanSyncServer>? _serverStarting;
  String? _localAddress;
  bool ready = false;

  /// The language picked in Settings, or null to follow the phone.
  Locale? locale;

  Future<void> setLocale(Locale? value) async {
    locale = value;
    notifyListeners();
    await _settings.setLanguage(value?.languageCode);
  }

  /// Light, dark, or following the phone (the default).
  ThemeMode themeMode = ThemeMode.system;

  Future<void> setThemeMode(ThemeMode value) async {
    themeMode = value;
    notifyListeners();
    await _settings.setTheme(value == ThemeMode.system ? null : value.name);
  }

  /// The groups in [groupOrder].
  List<GroupReplica> get groups =>
      sortGroups(_groups.values, order: groupOrder, favorites: favorites);

  /// How the main screen sorts the groups, remembered on this phone.
  GroupOrder groupOrder = GroupOrder.latest;

  /// The groups marked as favorites on this phone. Never synced, so other
  /// members do not see them.
  Set<String> favorites = {};

  Future<void> setGroupOrder(GroupOrder order) async {
    groupOrder = order;
    notifyListeners();
    await _settings.setGroupOrder(
      order == GroupOrder.latest ? null : order.name,
    );
  }

  bool isFavorite(String groupId) => favorites.contains(groupId);

  /// Marks the group as a favorite or takes the mark away.
  Future<void> setFavorite(String groupId, bool favorite) async {
    favorites = {...favorites}..remove(groupId);
    if (favorite) favorites.add(groupId);
    notifyListeners();
    await _settings.setFavorites(favorites);
  }

  GroupReplica? group(String id) => _groups[id];

  /// Reads the saved language and theme. main() awaits this before the
  /// first frame, so the app never starts in the wrong mode.
  Future<void> loadAppearance() async {
    final language = await _settings.language();
    locale = language == null ? null : Locale(language);
    themeMode = switch (await _settings.theme()) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> init() async {
    me = await _identityStore.loadOrCreate();
    displayName = await _identityStore.displayName() ?? '';
    lightningAddress = await _identityStore.lightningAddress();
    await loadAppearance();
    groupOrder =
        GroupOrder.values.asNameMap()[await _settings.groupOrder()] ??
        GroupOrder.latest;
    for (final g in await _groupStore.loadAll()) {
      _groups[g.groupId] = g;
    }
    // Kept as stored, also for a group that could not be read this time,
    // so its mark is still there once it loads again.
    favorites = await _settings.favorites();
    lastBackupAt = await _settings.lastBackupAt();
    otherPhoneSeenAt = await _settings.otherPhoneSeenAt();
    _restoringMember = await _settings.restoringMember();
    if (_restoringMember == me.publicKeyHex) {
      // Killed after the identity was saved, so the restore is complete.
      _restoringMember = null;
      await _settings.setRestoringMember(null);
    }
    ready = true;
    notifyListeners();
    await _startBackgroundSync();
  }

  /// Keeps groups up to date without the user doing anything: listens for
  /// nearby members, finds Teili phones on the Wi-Fi, and while the app is
  /// open syncs every group with those phones, with members' phones it has
  /// met before and, if enabled, the Nostr relays.
  /// Runs right away, every [syncInterval], and whenever the app comes back
  /// to the foreground. Phones cannot sync while the app is closed.
  Future<void> _startBackgroundSync() async {
    try {
      await ensureListening();
    } catch (_) {
      // No network permission or no interface; relays may still work.
    }
    await _startDiscovery();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _restartTimer();
        _startDiscovery();
        syncAllInBackground();
      },
      onPause: () {
        _syncTimer?.cancel();
        _discovery.stop().ignore();
      },
    );
    _restartTimer();
    unawaited(syncAllInBackground());
  }

  Future<void> _startDiscovery() async {
    final port = _server?.port;
    if (port == null) return;
    try {
      await _discovery.start(port);
    } catch (_) {
      // mDNS not available here (tests, desktop without a responder).
      await _discovery.stop().catchError((Object _) {});
    }
  }

  void _restartTimer() {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(syncInterval, (_) => syncAllInBackground());
  }

  /// Syncs every group once; failures are silent and retried next round.
  /// If called while a round runs, one more round follows.
  Future<void> syncAllInBackground() async {
    if (_syncingAll) {
      _syncAllAgain = true;
      return;
    }
    _syncingAll = true;
    try {
      do {
        _syncAllAgain = false;
        for (final g in _groups.values.toList()) {
          await syncGroupInBackground(g);
        }
      } while (_syncAllAgain);
    } finally {
      _syncingAll = false;
    }
  }

  /// Syncs [g] with members' phones it has met before, Teili phones found
  /// on the Wi-Fi and its relays if enabled. A found phone that is not in
  /// the group refuses, which costs one short connection.
  /// If called while a sync of [g] runs, it runs once more afterwards so
  /// fresh local changes still go out.
  Future<void> syncGroupInBackground(GroupReplica g) async {
    if (!backgroundSync) return;
    if (_syncRunning.containsKey(g.groupId)) {
      _syncAgain.add(g.groupId);
      return;
    }
    await _startPass(g).done;
  }

  /// Syncs [g] right away, the way the sync button in a group does. Joins a
  /// round that is already running rather than starting a second one.
  /// Gives up waiting after [wait], while the round itself finishes in the
  /// background. Returns how many new changes came in since the call, or
  /// null when no phone and no relay could be reached by then.
  Future<int?> syncNow(
    GroupReplica g, {
    Duration wait = const Duration(seconds: 20),
  }) async {
    final before = g.events.length;
    final pass = _syncRunning[g.groupId] ?? _startPass(g);
    try {
      await pass.done.timeout(wait);
    } on TimeoutException {
      // Still trying, it carries on without the button.
    }
    if (!pass.reached) return null;
    return g.events.length - before;
  }

  _SyncPass _startPass(GroupReplica g) {
    final pass = _SyncPass();
    _syncRunning[g.groupId] = pass;
    pass.done = _syncPass(g, pass).whenComplete(() {
      _syncRunning.remove(g.groupId);
      if (_syncAgain.remove(g.groupId)) _pushChanges(g);
    });
    return pass;
  }

  /// One round with members' phones met before, Teili phones on the Wi-Fi
  /// and the group's relays if it uses them, all at once. Marks [pass] as
  /// reached as soon as one of them answers.
  Future<void> _syncPass(GroupReplica g, _SyncPass pass) async {
    final relays = g.relays;
    var lanReceived = 0;
    Future<void> phone(String address) async {
      final addr = parseAddress(address);
      // Skip this phone's own address. Android emulators all share
      // 10.0.2.15, so an emulator's invite can point back at itself.
      if (addr == null || address == _localAddress) return;
      try {
        final r = await syncWith(
          g,
          addr.$1,
          addr.$2,
          connectTimeout: const Duration(seconds: 3),
        );
        // A picture that came in goes on to the relays too.
        lanReceived += r.received + (r.picture ? 1 : 0);
        pass.reached = true;
      } catch (_) {
        // That phone is off, asleep, on another network or not in the group.
      }
    }

    Future<void> relay(String url) async {
      try {
        if (g.catchingUp) {
          await _readRelaysWhileCatchingUp(g, [url]);
        } else {
          final r = await _nostr.sync(g, [url]);
          if (r.received > 0 || r.picture) await _commit(g);
        }
        pass.reached = true;
      } catch (_) {
        // Offline or the relay is down; next round.
      }
    }

    await Future.wait([
      for (final a in {
        ...g.peerAddresses.take(3),
        ..._discovery.addresses.take(8),
      })
        phone(a),
      for (final url in relays) relay(url),
    ]);
    // What came in from phones goes on to the relays, for members who are
    // not nearby.
    if (lanReceived > 0 && relays.isNotEmpty) {
      await Future.wait([for (final url in relays) relay(url)]);
    }
  }

  /// While [g] catches up, its relays are only read. What this phone would
  /// put there is old, and a relay holding it because this phone put it
  /// there would prove nothing. Ends the wait once a relay holds everything
  /// written since the backup, see [GroupReplica.relayCoversBackup].
  /// Throws [SyncException] if no relay answered.
  Future<void> _readRelaysWhileCatchingUp(
    GroupReplica g,
    List<String> relays,
  ) async {
    final events = await _nostr.fetch(g, relays);
    if (await g.merge(events) > 0) await _commit(g);
    if (g.catchingUp &&
        g.relayCoversBackup({for (final e in events) e.id}, me.publicKeyHex)) {
      await caughtUp(g);
    }
  }

  /// Ends the wait of a group restored from a backup file, see
  /// [GroupReplica.catchingUp]. From now on this phone writes again,
  /// numbered after everything that came in. A Lightning address set on
  /// this phone meanwhile goes out now. Otherwise one that differs in the
  /// group was set by the old phone after the backup, so this phone takes
  /// it on.
  Future<void> caughtUp(GroupReplica g) async {
    if (!g.catchingUp) return;
    final pending = g.lightningPending;
    g.endCatchUp();
    await _commit(g);
    final mine = g.state.members[me.publicKeyHex];
    final there = mine?.lightningAddress ?? '';
    if (mine != null && !mine.left && there != (lightningAddress ?? '')) {
      if (pending) {
        await g.append(me, EventType.memberRenamed, {
          'name': mine.name,
          'lightningAddress': lightningAddress ?? '',
        });
        await _commit(g);
      } else {
        try {
          await setLightningAddress(there);
        } on FormatException {
          // Not one this version understands, so the phone keeps its own.
        }
      }
    }
    _pushChanges(g);
  }

  /// Ends the wait of [g] without having reached anyone, after the person
  /// was warned, see [GroupReplica.mayWriteAnyway].
  Future<void> writeAnyway(GroupReplica g) => caughtUp(g);

  /// Where others can pay this member back; shared with every group.
  String? lightningAddress;

  /// Sets or, with null or '', removes the Lightning address or LNURL-pay,
  /// and tells every group this phone is a member of. Throws
  /// [FormatException] for something that is neither.
  Future<void> setLightningAddress(String? text) async {
    final t = text?.trim() ?? '';
    final address = t.isEmpty ? null : normalizePayTarget(t);
    if (t.isNotEmpty && address == null) {
      throw const FormatException('Not a Lightning address');
    }
    lightningAddress = address;
    await _identityStore.setLightningAddress(address);
    for (final g in _groups.values.toList()) {
      // It follows once the group has caught up, see [caughtUp].
      if (g.catchingUp) {
        g.lightningPending = true;
        await _commit(g);
        continue;
      }
      final mine = g.state.members[me.publicKeyHex];
      if (mine == null || mine.left) continue;
      if (mine.lightningAddress == address) continue;
      await g.append(me, EventType.memberRenamed, {
        'name': mine.name,
        'lightningAddress': address ?? '',
      });
      await _commit(g);
      _pushChanges(g);
    }
    notifyListeners();
  }

  /// Records that [t] was paid, as a bill from the payer for the recipient,
  /// so every balance moves by the amount.
  Future<void> recordSettlement(GroupReplica g, Transfer t) async {
    final id = toHex(SecretKeyData.random(length: 12).bytes);
    await g.append(me, EventType.expenseAdded, {
      'expenseId': id,
      'title': settledWithLightningTitle,
      'amount': t.amount,
      'payer': t.from,
      'participants': [t.to],
      'date': DateTime.now().millisecondsSinceEpoch,
      'settlement': true,
    });
    await _commit(g);
    _pushChanges(g);
  }

  Future<void> setDisplayName(String name) async {
    displayName = name.trim();
    await _identityStore.setDisplayName(displayName);
    notifyListeners();
  }

  /// The identity can only be swapped while this phone holds no group:
  /// every group's entries are signed by the identity that wrote them.
  bool get canChangeIdentity => _groups.isEmpty;

  /// Rolls a new identity, and with it a new member id and avatar. Only
  /// before the first group, see [canChangeIdentity].
  Future<void> rerollIdentity() => _changeIdentity(() async {
    final id = await Identity.generate();
    await _identityStore.save(id);
    me = id;
    await _keepNotificationsFor(id);
  });

  /// Identity changes run one after another, so a roll that is still
  /// saving cannot overwrite a restored identity, and the check for groups
  /// happens right before each change.
  Future<void> _identityChange = Future.value();

  Future<void> _changeIdentity(
    Future<void> Function() change, {
    String? restoring,
  }) {
    final next = _identityChange.then((_) async {
      // A restore cut short may go on over its own groups.
      if (!canChangeIdentity &&
          (restoring == null || restoring != _restoringMember)) {
        throw StateError('This phone already has groups');
      }
      await change();
      notifyListeners();
    });
    _identityChange = next.catchError((_) {});
    return next;
  }

  /// The background check tells this phone's own entries apart by the
  /// member id it stored when notifications were turned on.
  Future<void> _keepNotificationsFor(Identity id) async {
    if (await _settings.notificationsEnabled()) {
      await _settings.setNotifications(true, id.publicKeyHex);
    }
  }

  /// Everything a new phone needs to continue as this member. Join prompts
  /// already answered stay behind: that list only grows and would make the
  /// code too big for a QR code. At worst the new phone asks once more.
  IdentityMove identityMove() => IdentityMove(
    seed: me.seed,
    name: displayName,
    lightningAddress: lightningAddress,
    groups: [
      for (final g in _groups.values)
        MovedGroup(
          groupId: g.groupId,
          groupKey: g.groupKey,
          relays: g.relays,
          peerAddresses: g.peerAddresses.take(3).toList(),
        ),
    ],
  );

  /// Continues as the member from [move] on this phone. Each group starts
  /// empty and fills in from the other members' phones and the relays; no
  /// join is written, because this member already is one.
  Future<void> restoreIdentity(IdentityMove move) async {
    await _changeIdentity(() => _restore(move));
    unawaited(syncAllInBackground());
  }

  Future<void> _restore(IdentityMove move) async {
    final id = await Identity.fromSeed(move.seed);
    await _identityStore.save(id);
    me = id;
    if (move.name.trim().isNotEmpty) {
      displayName = move.name.trim();
      await _identityStore.setDisplayName(displayName);
    }
    final address = normalizePayTarget(move.lightningAddress ?? '');
    lightningAddress = address;
    await _identityStore.setLightningAddress(address);
    await _keepNotificationsFor(id);
    for (final m in move.groups) {
      _deleted.remove(m.groupId);
      await _commit(
        GroupReplica(
          groupId: m.groupId,
          groupKey: m.groupKey,
          peerAddresses: m.peerAddresses,
          handledJoinPrompts: m.handledJoinPrompts,
          bootstrapRelays: m.relays.where((r) => r.startsWith('wss://')),
          // Its history decides, once it arrives.
          lastActivity: 0,
        ),
      );
    }
  }

  /// When this phone last saved a backup file, in milliseconds since 1970,
  /// or null.
  int? lastBackupAt;

  /// When this phone last saw another phone write as this member, so that
  /// entries had to be renumbered, or null.
  int? otherPhoneSeenAt;

  Future<void> _noticeOtherPhone() async {
    otherPhoneSeenAt = DateTime.now().millisecondsSinceEpoch;
    notifyListeners();
    await _settings.setOtherPhoneSeenAt(otherPhoneSeenAt);
  }

  /// Hides the warning about another phone until it happens again.
  Future<void> dismissOtherPhone() async {
    otherPhoneSeenAt = null;
    notifyListeners();
    await _settings.setOtherPhoneSeenAt(null);
  }

  /// Everything for a backup file, see [IdentityBackup].
  IdentityBackup identityBackup() => IdentityBackup(
    seed: me.seed,
    name: displayName,
    lightningAddress: lightningAddress,
    createdAt: DateTime.now().millisecondsSinceEpoch,
    groups: [for (final g in _groups.values) g.toBackupJson()],
    favorites: favorites,
    groupOrder: groupOrder == GroupOrder.latest ? null : groupOrder.name,
  );

  /// Notes that a backup file was saved just now.
  Future<void> backupSaved() async {
    lastBackupAt = DateTime.now().millisecondsSinceEpoch;
    notifyListeners();
    await _settings.setLastBackupAt(lastBackupAt!);
  }

  /// The member of a restore from a file that was cut short, or null. Its
  /// groups are here, the identity is not yet. Restoring the same member
  /// again finishes it.
  String? _restoringMember;

  /// Whether a restore from a file was cut short, see [_restoringMember].
  bool get restoreUnfinished => _restoringMember != null;

  /// What a restore of [backup] would do on this phone.
  Future<BackupFit> backupFit(IdentityBackup backup) async {
    if (toB64Url(backup.seed) == toB64Url(me.seed)) return BackupFit.same;
    if (canChangeIdentity) return BackupFit.replace;
    final id = await backupMemberId(backup);
    return id == _restoringMember ? BackupFit.replace : BackupFit.blocked;
  }

  /// Continues as the member of [backup] on this phone, or, if it is this
  /// member already, adds what it holds to the groups here. Nothing is
  /// removed: merging keeps every entry of both. Groups that come back
  /// whole wait to catch up before this phone writes in them again, see
  /// [GroupReplica.catchingUp]. Every entry is checked again, and forged
  /// ones are left out and counted.
  ///
  /// The groups are saved first and the identity last. A restore cut short
  /// leaves groups this identity is no member of, and restoring the same
  /// member again finishes it, see [restoreUnfinished].
  Future<RestoreResult> restoreBackup(IdentityBackup backup) async {
    switch (await backupFit(backup)) {
      case BackupFit.blocked:
        throw StateError('This phone already has groups');
      case BackupFit.replace:
        final id = await backupMemberId(backup);
        var result = const RestoreResult(added: 0, dropped: 0);
        await _changeIdentity(() async {
          _restoringMember = id;
          await _settings.setRestoringMember(id);
          result = await _addBackupGroups(backup, id);
          await _restoreIdentityOf(backup);
          _restoringMember = null;
          await _settings.setRestoringMember(null);
        }, restoring: id);
        unawaited(syncAllInBackground());
        return result;
      case BackupFit.same:
        final result = await _addBackupGroups(backup, me.publicKeyHex);
        notifyListeners();
        unawaited(syncAllInBackground());
        return result;
    }
  }

  Future<void> _restoreIdentityOf(IdentityBackup backup) async {
    final id = await Identity.fromSeed(backup.seed);
    await _identityStore.save(id);
    me = id;
    if (backup.name.trim().isNotEmpty) {
      displayName = backup.name.trim();
      await _identityStore.setDisplayName(displayName);
    }
    final address = normalizePayTarget(backup.lightningAddress ?? '');
    lightningAddress = address;
    await _identityStore.setLightningAddress(address);
    await _keepNotificationsFor(id);
    final order = GroupOrder.values.asNameMap()[backup.groupOrder];
    if (order != null) await setGroupOrder(order);
  }

  Future<RestoreResult> _addBackupGroups(
    IdentityBackup backup,
    String member,
  ) async {
    var added = 0;
    var dropped = 0;
    for (final json in backup.groups) {
      final GroupReplica copy;
      try {
        final groupId = json['groupId'] as String;
        // Checked again here, as anyone who knows the password could have
        // changed the file. A forged entry is left out.
        final good = <Map<String, Object?>>[];
        for (final raw in (json['events'] as List? ?? const [])) {
          final e = GroupEvent.tryFromJson(raw);
          if (e != null && e.groupId == groupId && await e.verify()) {
            good.add(e.toJson());
          } else {
            dropped++;
          }
        }
        copy = GroupReplica.fromJson({...json, 'events': good, 'heldSince': 0});
      } catch (_) {
        continue;
      }
      final here = _groups[copy.groupId];
      if (here != null) {
        // The same member on both sides, so this phone's own numbering
        // already counts past the entries of the backup.
        await here.merge(copy.events);
        if (copy.picture case final bytes?) here.offerPicture(bytes);
        await _commit(here);
        continue;
      }
      _deleted.remove(copy.groupId);
      if (_mayHaveMore(copy, member)) copy.startCatchUp(member);
      await _commit(copy);
      added++;
    }
    if (backup.favorites.isNotEmpty) {
      favorites = {...favorites, ...backup.favorites};
      await _settings.setFavorites(favorites);
    }
    return RestoreResult(added: added, dropped: dropped);
  }

  /// Whether entries newer than the backup can be anywhere else: on the
  /// relays or the phones of other members. A group of one person on Wi-Fi
  /// only has no one to wait for.
  bool _mayHaveMore(GroupReplica g, String member) {
    final s = g.state;
    if (s.nostrRelays.isNotEmpty || g.bootstrapRelays.isNotEmpty) return true;
    return s.members.values.any((m) => m.id != member && !m.managed && !m.left);
  }

  Future<GroupReplica> createGroup(
    String name,
    String currency, {
    String? icon,
    GroupColor? color,
  }) async {
    final g = await GroupReplica.found(
      creator: me,
      name: name.trim(),
      creatorName: displayName,
      currency: currency,
      lightningAddress: lightningAddress,
      icon: icon,
      color: color,
    );
    // Remote sync is on by default, so invites carry the relays and members
    // who are not nearby still get every bill. It can be turned off per group.
    await g.append(me, EventType.groupSettings, {
      'nostrRelays': NostrSync.defaultRelays,
    });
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
    Map<String, int>? percentages,
    Map<String, int>? exactAmounts,
    Map<String, int>? weights,
    bool settlement = false,
    String? categoryId,
  }) async {
    final id = toHex(SecretKeyData.random(length: 12).bytes);
    await g.append(me, EventType.expenseAdded, {
      'expenseId': id,
      'title': title.trim(),
      'amount': amount,
      'payer': payer,
      'participants': participants,
      ...splitBody(
        percentages: percentages,
        exactAmounts: exactAmounts,
        weights: weights,
      )..removeWhere((_, v) => v == null),
      'date': date.millisecondsSinceEpoch,
      if (settlement) 'settlement': true,
      'category': ?categoryId,
    });
    await _commit(g);
    _pushChanges(g);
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
    _pushChanges(g);
  }

  /// The id of the category called [name], added to the group first when
  /// there is none by that name yet. Null for an empty name.
  Future<String?> categoryFor(GroupReplica g, String name) async {
    final existing = g.state.categoryNamed(name);
    if (existing != null) return existing.id;
    return _createCategory(g, name);
  }

  Future<String?> _createCategory(
    GroupReplica g,
    String name, {
    bool listed = false,
  }) async {
    final clean = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty) return null;
    final id = toHex(SecretKeyData.random(length: 12).bytes);
    await g.append(me, EventType.categoryCreated, {
      'categoryId': id,
      'name': clean.length > maxCategoryLength
          ? clean.substring(0, maxCategoryLength).trim()
          : clean,
      // Offered for bills before it has any, see categoriesOffered.
      if (listed) 'listed': true,
    });
    return id;
  }

  /// Adds a category called [name] on the Categories screen. Returns its
  /// id, or null when the name is empty or a category of that name exists,
  /// in which case nothing is added.
  Future<String?> addCategory(GroupReplica g, String name) async {
    if (g.state.categoryNamed(name) != null) return null;
    final id = await _createCategory(g, name, listed: true);
    if (id == null) return null;
    await _commit(g);
    _pushChanges(g);
    return id;
  }

  /// Removes category [categoryId] and every category of its name. Its
  /// bills stay and have no category from then on.
  Future<void> removeCategory(GroupReplica g, String categoryId) async {
    await g.append(me, EventType.categoryRemoved, {
      'categoryId': categoryId,
      // The categories shown as this one here, so a rename or merge from
      // another phone that comes first does not take another one with it.
      'categoryIds': g.state.categoryIdsLike(categoryId),
    });
    await _commit(g);
    _pushChanges(g);
  }

  /// Renames category [categoryId] on every bill. A name another category
  /// already has merges the two.
  Future<void> renameCategory(
    GroupReplica g,
    String categoryId,
    String name,
  ) async {
    await g.append(me, EventType.categoryRenamed, {
      'categoryId': categoryId,
      'name': name.trim(),
    });
    await _commit(g);
    _pushChanges(g);
  }

  Future<void> deleteExpense(GroupReplica g, String expenseId) async {
    await g.append(me, EventType.expenseDeleted, {'expenseId': expenseId});
    await _commit(g);
    _pushChanges(g);
  }

  /// Members I invited who joined after some bills were added and whom I
  /// have not yet been asked about on this phone.
  List<Member> pendingJoinPrompts(GroupReplica g) {
    final s = g.state;
    return [
      for (final m in s.activeMembers)
        if (m.invitedBy == me.publicKeyHex &&
            !g.handledJoinPrompts.contains('${m.id}@${m.joinLamport}') &&
            // Asked already while they were a managed member.
            !g.handledJoinPrompts.contains(
              '${m.claimedFrom}@${m.joinLamport}',
            ) &&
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
    _pushChanges(g);
  }

  Future<void> markJoinPromptHandled(GroupReplica g, String memberId) async {
    final m = g.state.members[memberId];
    if (m == null) return;
    g.handledJoinPrompts.add('${m.id}@${m.joinLamport}');
    await _commit(g);
  }

  /// Adds a person without the app, for example a child, with me as their
  /// guardian. Returns their member id.
  Future<String> addManagedMember(GroupReplica g, String name) async {
    final id = 'managed-${toHex(SecretKeyData.random(length: 16).bytes)}';
    await g.append(me, EventType.memberManaged, {
      'memberId': id,
      'name': name.trim(),
    });
    await _commit(g);
    _pushChanges(g);
    return id;
  }

  Future<void> renameManagedMember(
    GroupReplica g,
    String memberId,
    String name,
  ) async {
    await g.append(me, EventType.managedRenamed, {
      'memberId': memberId,
      'name': name.trim(),
    });
    await _commit(g);
    _pushChanges(g);
  }

  Future<void> addGuardian(
    GroupReplica g,
    String memberId,
    String guardian,
  ) async {
    await g.append(me, EventType.guardianAdded, {
      'memberId': memberId,
      'guardian': guardian,
    });
    await _commit(g);
    _pushChanges(g);
  }

  Future<void> stepDownAsGuardian(GroupReplica g, String memberId) =>
      removeGuardian(g, memberId, me.publicKeyHex);

  /// Takes away [guardian]'s right to act for [memberId]. They stay in the
  /// group, and their bills and earlier changes stay as they are.
  Future<void> removeGuardian(
    GroupReplica g,
    String memberId,
    String guardian,
  ) async {
    await g.append(me, EventType.guardianRemoved, {
      'memberId': memberId,
      'guardian': guardian,
    });
    await _commit(g);
    _pushChanges(g);
  }

  /// A hand-over code for [memberId]: an invite that lets the person join
  /// with their own phone and take over their place. The token is new each
  /// time and only its hash goes into the group's log.
  Future<Invite> offerHandover(GroupReplica g, String memberId) async {
    final token = toB64Url(SecretKeyData.random(length: 24).bytes);
    await g.append(me, EventType.handoverOffered, {
      'memberId': memberId,
      'tokenHash': handoverTokenHash(token),
    });
    await _commit(g);
    _pushChanges(g);
    return Invite(
      groupId: g.groupId,
      groupName: g.state.name,
      groupKey: g.groupKey,
      inviter: me.publicKeyHex,
      lamport: g.maxLamport,
      address: await ensureListening(),
      relays: g.state.nostrRelays,
      managedId: memberId,
      managedName: g.state.members[memberId]?.name,
      token: token,
    );
  }

  /// Removes the group from this phone only. Other members keep their copies;
  /// once everyone has deleted it, it no longer exists anywhere.
  Future<void> deleteGroupLocally(String groupId) async {
    _deleted.add(groupId);
    _groups.remove(groupId);
    await _groupStore.delete(groupId);
    if (favorites.contains(groupId)) {
      await setFavorite(groupId, false);
    } else {
      notifyListeners();
    }
  }

  /// Starts listening for nearby phones (if not already) and returns the
  /// `host:port` to put in QR codes, or null when there is no network.
  Future<String?> ensureListening() async {
    // Shared by callers that arrive while the server is still starting, so
    // only one server is ever bound.
    final server = await (_serverStarting ??=
        LanSyncServer.start(
          port: preferredPort,
          lookup: _groupByLanTag,
          onSynced: (g, r, peerAddress) {
            final newPeer = peerAddress != null && g.rememberPeer(peerAddress);
            // A member's phone that synced with this one ends the wait of
            // a restored group, see [caughtUp].
            if (g.catchingUp) {
              unawaited(caughtUp(g));
            } else if (r.received > 0 || r.picture || newPeer) {
              _commit(g);
            }
          },
        ).then(
          (s) => _server = s,
          onError: (Object e, StackTrace st) {
            _serverStarting = null;
            Error.throwWithStackTrace(e, st);
          },
        ));
    final ip = await localIpv4();
    _localAddress = ip == null ? null : '$ip:${server.port}';
    return _localAddress;
  }

  Future<GroupReplica?> _groupByLanTag(String tag) async {
    for (final g in _groups.values.toList()) {
      final t = _lanTags[g.groupId] ??= await lanTagFor(g.groupKey);
      if (t == tag) return _groups[g.groupId];
    }
    return null;
  }

  Future<void> stopListening() async {
    await _discovery.stop();
    final starting = _serverStarting;
    _serverStarting = null;
    _server = null;
    try {
      await (await starting)?.stop();
    } catch (_) {
      // It never started.
    }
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
  /// The history is fetched before the join is written: if this phone
  /// deleted the group earlier, the others still hold its old events and
  /// new ones must continue after them.
  ///
  /// A hand-over code takes over the managed member instead, keeping their
  /// name unless [keepName] is false. Their avatar becomes this phone's own,
  /// on every bill too, since the bills move to this member's key.
  Future<(GroupReplica, SyncResult?)> joinFromInvite(
    Invite inv, {
    bool keepName = true,
    void Function(JoinStep step)? onStep,
  }) async {
    _deleted.remove(inv.groupId);
    final g =
        _groups[inv.groupId] ??
        GroupReplica(
          groupId: inv.groupId,
          groupKey: inv.groupKey,
          // Kept until the group's own relay list arrives, so a join made
          // offline still finds the history on the relays later.
          bootstrapRelays: inv.relays.where((r) => r.startsWith('wss://')),
        );
    final addr = inv.address == null ? null : parseAddress(inv.address!);
    // Remember the inviter even if unreachable now. Background sync keeps
    // trying while the app is open.
    if (addr != null) g.rememberPeer(inv.address!);
    // A group new to this phone is joined and saved before syncing, so it is
    // in the list right away and a join cut short by closing the app is not
    // lost. Should this phone's key be a member already, the join is simply
    // ignored. A hand-over and a group already here need the history first.
    var joined = false;
    if (!inv.isHandover && !_groups.containsKey(inv.groupId)) {
      await g.append(me, EventType.memberJoined, {
        'name': displayName,
        'invitedBy': inv.inviter,
        'lightningAddress': lightningAddress ?? '',
      }, minLamport: inv.lamport + 1);
      joined = true;
      await _commit(g);
    }
    SyncResult? result;
    if (addr != null) {
      try {
        await ensureListening();
      } catch (_) {}
      try {
        if (inv.address != _localAddress) {
          onStep?.call(JoinStep.nearby);
          result = await lanSync(
            addr.$1,
            addr.$2,
            g,
            listenPort: _server?.port,
          );
          // The inviter is a member, so a restored group has caught up.
          if (g.catchingUp) await caughtUp(g);
        }
      } catch (_) {
        // Not reachable now; try the relays, if the group uses them.
      }
    }
    if (result == null && inv.relays.isNotEmpty) {
      onStep?.call(JoinStep.relays);
      try {
        if (g.catchingUp) {
          await _readRelaysWhileCatchingUp(g, inv.relays);
        } else {
          result = await _nostr.sync(g, inv.relays);
        }
      } catch (_) {
        // Offline; the next sync will bring the history.
      }
    }
    if (inv.isHandover && !g.state.isActiveMember(me.publicKeyHex)) {
      final known = _groups.containsKey(g.groupId);
      if (!g.state.wasTakenOver(inv.managedId!)) {
        await _refuseWhileCatchingUp(g);
        await g.append(me, EventType.memberClaimed, {
          'memberId': inv.managedId,
          'token': inv.token,
          'name': keepName ? '' : displayName,
          'lightningAddress': lightningAddress ?? '',
        }, minLamport: inv.lamport + 1);
      }
      final outcome = handoverOutcome(
        g.state,
        inv,
        me.publicKeyHex,
        synced: result != null,
      );
      if (outcome == HandoverOutcome.taken ||
          outcome == HandoverOutcome.invalid) {
        // Not a member, so the group is of no use on this phone. One that
        // was here before is left as it was.
        if (known) await _commit(g);
        throw HandoverRefused(outcome);
      }
    } else if (!joined && !g.state.isActiveMember(me.publicKeyHex)) {
      await _refuseWhileCatchingUp(g);
      await g.append(me, EventType.memberJoined, {
        'name': displayName,
        'invitedBy': inv.inviter,
        // Always said, also when there is none: on a rejoin an old one
        // must not come back.
        'lightningAddress': lightningAddress ?? '',
      }, minLamport: inv.lamport + 1);
    }
    await _commit(g);
    _pushChanges(g);
    return (g, result);
  }

  /// A restored group that has not caught up cannot be joined again or
  /// taken over yet. What came in so far is kept.
  Future<void> _refuseWhileCatchingUp(GroupReplica g) async {
    if (!g.catchingUp) return;
    await _commit(g);
    throw const CatchingUpException();
  }

  Future<SyncResult> syncWith(
    GroupReplica g,
    String host,
    int port, {
    Duration connectTimeout = const Duration(seconds: 10),
  }) async {
    final r = await lanSync(
      host,
      port,
      g,
      listenPort: _server?.port,
      connectTimeout: connectTimeout,
    );
    final newPeer = g.rememberPeer('$host:$port');
    if (r.received > 0 || r.picture || newPeer) await _commit(g);
    // A member's phone answered, so a restored group has caught up.
    if (g.catchingUp) await caughtUp(g);
    return r;
  }

  /// Turns the opt-in Nostr relay sync on (non-empty [relays]) or off for
  /// the whole group. The setting itself syncs to every member.
  Future<void> setNostrRelays(GroupReplica g, List<String> relays) async {
    await g.append(me, EventType.groupSettings, {'nostrRelays': relays});
    await _commit(g);
    _pushChanges(g);
  }

  /// Sends local changes out right away instead of waiting for the timer.
  void _pushChanges(GroupReplica g) {
    unawaited(syncGroupInBackground(g));
  }

  Future<void> _commit(GroupReplica g) async {
    if (_deleted.contains(g.groupId)) return;
    // A group still catching up writes nothing, its repair waits too.
    var repaired = false;
    if (!g.catchingUp) {
      final repair = await g.repairOwnConflictsFrom(me);
      repaired = repair.changed;
      // Only entries written while this phone held the group come from
      // another phone. Older ones are this phone's own, as after deleting
      // the group and joining it again.
      if (repair.otherPhone) unawaited(_noticeOtherPhone());
    }
    // Checked again: the group may have been deleted during the repair.
    // No await between this check and queuing the save.
    if (_deleted.contains(g.groupId)) return;
    _groups[g.groupId] = g;
    final saved = _groupStore.save(g);
    notifyListeners();
    await saved;
    if (repaired) _pushChanges(g);
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    _lifecycle?.dispose();
    _discovery.stop().ignore();
    _server?.stop();
    super.dispose();
  }
}

/// What a restore from a file did: how many groups it added and how many
/// entries it left out because their signature did not fit.
class RestoreResult {
  const RestoreResult({required this.added, required this.dropped});
  final int added;
  final int dropped;
}

/// A sync round of one group, which the sync button can join.
class _SyncPass {
  late final Future<void> done;

  /// Whether a phone or relay answered.
  bool reached = false;
}

/// How the main screen sorts the groups.
enum GroupOrder {
  /// The latest relevant change first, the default.
  latest,

  /// By name, ignoring case and with umlauts like their letter.
  name,

  /// Favorites first, then the others, each by latest change.
  favorites,
}

/// How a group name sorts: case does not matter, and letters with marks
/// sort like their plain letter, the German way (Ä like A, ß like ss).
String nameSortKey(String name) {
  const plain = {
    'ä': 'a', 'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'å': 'a', //
    'ö': 'o', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ø': 'o', //
    'ü': 'u', 'ù': 'u', 'ú': 'u', 'û': 'u', //
    'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
    'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i', //
    'ç': 'c', 'ñ': 'n', 'ß': 'ss', 'ÿ': 'y',
  };
  final out = StringBuffer();
  for (final c in name.trim().toLowerCase().split('')) {
    out.write(plain[c] ?? c);
  }
  return out.toString();
}

/// [groups] in [order]. Ties go by name and then by id, so the order never
/// depends on how they were loaded.
List<GroupReplica> sortGroups(
  Iterable<GroupReplica> groups, {
  GroupOrder order = GroupOrder.latest,
  Set<String> favorites = const {},
}) => groups.toList()
  ..sort((a, b) {
    int byName() {
      final n = nameSortKey(a.state.name).compareTo(nameSortKey(b.state.name));
      return n != 0 ? n : a.groupId.compareTo(b.groupId);
    }

    int byTime() {
      final t = b.lastActivity.compareTo(a.lastActivity);
      return t != 0 ? t : byName();
    }

    switch (order) {
      case GroupOrder.latest:
        return byTime();
      case GroupOrder.name:
        return byName();
      case GroupOrder.favorites:
        final fa = favorites.contains(a.groupId);
        final fb = favorites.contains(b.groupId);
        if (fa != fb) return fa ? -1 : 1;
        return byTime();
    }
  });

/// What restoring a backup file does on this phone.
enum BackupFit {
  /// The backup is of this member. Its groups and entries are added to
  /// those here.
  same,

  /// This phone has no group yet. Its identity is replaced by the one in
  /// the backup.
  replace,

  /// This phone already has groups of another member, so it cannot take
  /// the backup.
  blocked,
}
