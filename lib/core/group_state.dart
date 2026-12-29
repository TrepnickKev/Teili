import 'dart:convert';

import 'package:cryptography/dart.dart';

import 'bill_date.dart';
import 'bytes.dart';
import 'events.dart';
import 'lightning.dart';
import 'split.dart';
import 'group_icons.dart';
import 'group_picture.dart';
import 'group_replica.dart';
import 'group_style.dart';

export 'bill_date.dart';
export 'group_icons.dart';
export 'group_picture.dart' show GroupPicture;
export 'group_style.dart';

class Member {
  Member({
    required this.id,
    required this.name,
    required this.joinedAt,
    this.invitedBy,
    this.joinLamport = 0,
    this.managed = false,
  });
  final String id;
  String name;
  final int joinedAt;

  /// Who invited this member (null for the group's creator).
  String? invitedBy;

  /// Lamport time of the (latest) join; bills added before it are "earlier".
  int joinLamport;
  bool left = false;

  /// Where others can pay this member back, if they set one.
  String? lightningAddress;

  /// A person without the app, for example a child, whom [guardians] look
  /// after. Their id is random, not a key, so they never sign anything.
  final bool managed;

  /// Members who may change a managed member. Never empty for one.
  final Set<String> guardians = {};

  /// SHA-256 of the hand-over token a guardian showed last for this managed
  /// member, and who showed it. A newer code replaces it, and it stops
  /// working when that guardian steps down.
  final Map<String, String> handoverHashes = {};

  /// The managed member this member took over, if any.
  String? claimedFrom;
}

/// Ids of managed members: random, and never a 64-digit public key.
final _managedId = RegExp(r'^managed-[0-9a-f]{32}$');

bool isManagedMemberId(String id) => _managedId.hasMatch(id);

/// What a hand-over token is checked against. Synchronous, so every phone
/// can check it while folding the log.
String handoverTokenHash(String token) =>
    toHex(const DartSha256().hashSync(utf8.encode(token)).bytes);

/// A Lightning address from an event body: absent keeps [current], an empty
/// or invalid one clears it.
String? _lightningFrom(Map<String, Object?> b, String? current) {
  if (!b.containsKey('lightningAddress')) return current;
  final v = b['lightningAddress'];
  return v is String ? normalizePayTarget(v) : null;
}

class Expense {
  Expense({
    required this.id,
    required this.title,
    required this.amount,
    required this.payer,
    required this.participants,
    required this.date,
    required this.createdBy,
    this.addedLamport = 0,
    this.percentages,
    this.exactAmounts,
    this.weights,
    this.settlement = false,
    this.categoryId,
  });
  final String id;

  /// The category the bill is filed under, if any, see
  /// [GroupState.categoryOf]. Payments have none.
  String? categoryId;

  /// A payment from [payer] to the one participant, made to settle up.
  final bool settlement;

  /// Lamport time at which the bill was first added.
  final int addedLamport;
  String title;

  /// Minor units of the group currency.
  int amount;
  String payer;
  List<String> participants;

  /// Hundredths of a percent per participant (sum [fullShare]), or null when
  /// the bill is split equally.
  Map<String, int>? percentages;

  /// Minor units per participant, adding up to [amount], when the bill is
  /// split unequally. Wins over [percentages], which are then only there
  /// for older versions of Teili.
  Map<String, int>? exactAmounts;

  /// Thousandths of a share per participant (see [oneShare]) when the bill
  /// is split by shares. Wins over [percentages] like [exactAmounts].
  Map<String, int>? weights;

  SplitKind get splitKind => exactAmounts != null
      ? SplitKind.exact
      : weights != null
      ? SplitKind.shares
      : percentages != null
      ? SplitKind.percentage
      : SplitKind.equal;

  /// ms since epoch, as entered by the user.
  int date;
  final String createdBy;
  bool deleted = false;

  SplitInput get splitInput => SplitInput(
    amount: amount,
    payer: payer,
    participants: participants,
    percentages: percentages,
    exactAmounts: exactAmounts,
    weights: weights,
  );
}

/// A bill category of a group. Categories whose names only differ in case
/// or spaces count as one, see [GroupState.categories].
class Category {
  Category({
    required this.id,
    required this.name,
    required this.lamport,
    this.listed = false,
  });
  final String id;
  String name;

  /// Lamport time of its creation. The oldest of several same-named
  /// categories stands for all of them.
  final int lamport;

  /// Added on the Categories screen rather than with a bill, so it is
  /// offered for bills before it has any.
  final bool listed;

  /// Whether a bill was ever filed under it.
  bool used = false;

  /// Removed with categoryRemoved. Its bills have no category any more, and
  /// a new category of the same name is a new one.
  bool removed = false;
}

/// Longest category name.
const maxCategoryLength = 40;

/// How a category name is compared: case and extra spaces do not matter.
String categoryKey(String name) =>
    name.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

/// What a payment did to the payer's debt, see [GroupState.paymentKind].
enum PaymentKind {
  /// The payer owes the recipient nothing more, or nobody anything.
  settled,

  /// Less than the payer owed. [PaymentResult.open] is what is left.
  partial,

  /// More than the payer owed, or paid while owing nothing.
  other,
}

typedef PaymentResult = ({PaymentKind kind, int open});

/// One dated entry of the group's history.
class Activity {
  const Activity({
    required this.eventId,
    required this.type,
    required this.author,
    required this.timestamp,
    this.before,
    this.after,
    this.relays,
    this.invitedBy,
    this.lightningAddress,
    this.subject,
    this.guardian,
    this.categoryName,
    this.categoryBefore,
  });

  final String eventId;
  final EventType type;
  final String author;

  /// When it happened, by the clock of the author's phone (ms since epoch).
  final int timestamp;

  /// The bill before an edit or deletion.
  final Expense? before;

  /// The bill after it was added or edited.
  final Expense? after;

  /// For sync mode changes: the relays afterwards (empty = Wi-Fi only).
  final List<String>? relays;

  /// For joins: who invited the member that time.
  final String? invitedBy;

  /// For profile changes that set a Lightning address: the address, or ''
  /// when it was removed. Null for name changes.
  final String? lightningAddress;

  /// For changes to a managed member: whom it was about.
  final String? subject;

  /// For guardian changes: the guardian added or stepping down.
  final String? guardian;

  /// For category changes: the category's name afterwards.
  final String? categoryName;

  /// For category renames: the name before.
  final String? categoryBefore;

  String? get expenseId => after?.id ?? before?.id;
}

/// The group as it looks after applying every valid event in the shared
/// total order. Invalid events (non-members, bad references) are skipped
/// rather than rejected, so all phones skip the same ones.
class GroupState {
  GroupState._(this.groupId);

  final String groupId;
  String? creator;
  String name = '';
  String currency = 'EUR';

  /// The id of the icon a member picked, see [groupIcons], or null for
  /// the automatic one that follows the name.
  String? pickedIcon;

  /// The colour a member picked, or null for the automatic one.
  GroupColor? pickedColor;

  /// The background picture all members see, or null for the icon.
  GroupPicture? picture;

  /// The group's icon: the one picked, or one that fits its name.
  String get icon => pickedIcon ?? automaticIcon(name);

  /// The group's colour: the one picked, or one from its id, so that groups
  /// don't all look the same.
  GroupColor get color => pickedColor ?? GroupColor.fromId(groupId);

  /// Relays for Nostr Relay sync; empty means Wi-Fi only.
  List<String> nostrRelays = const [];

  /// Whether a settings entry has set [nostrRelays] yet. Until then an
  /// empty list only means that entry has not arrived.
  bool relaysKnown = false;
  final Map<String, Member> members = {};
  final Map<String, Expense> _expenses = {};

  /// Every category ever created, also those that share a name.
  final Map<String, Category> _categories = {};

  /// Every version of every bill, also older ones kept in [history], so a
  /// takeover can move all of them to the new member.
  final List<Expense> _versions = [];

  /// Managed members who were taken over, and by whom.
  final Map<String, String> _claimedBy = {};

  /// [id], or the member who took it over.
  String resolve(String id) => _claimedBy[id] ?? id;

  /// The member [id] stands for now, also after a takeover.
  Member? member(String id) => members[resolve(id)];

  /// A takeover by [who] that every phone ignores, or null. Shown to the
  /// person, who is then not a member of the group. Null too while the
  /// managed member is unknown here, because the history has not arrived.
  GroupEvent? refusedTakeover(String who) {
    if (isActiveMember(who)) return null;
    for (final e in ignored.reversed) {
      if (e.type != EventType.memberClaimed || e.author != who) continue;
      final id = e.body['memberId'];
      if (id is String && (members.containsKey(id) || wasTakenOver(id))) {
        return e;
      }
    }
    return null;
  }

  /// Whether the managed member [memberId] was taken over by someone.
  bool wasTakenOver(String memberId) => _claimedBy.containsKey(memberId);

  /// Whether [who] may change the managed member [memberId].
  bool isGuardian(String memberId, String who) {
    final m = members[memberId];
    return m != null &&
        m.managed &&
        !m.left &&
        m.guardians.contains(who) &&
        isActiveMember(who);
  }

  /// Events that were skipped as invalid (useful for debugging).
  final List<GroupEvent> ignored = [];

  /// Everything that happened, oldest first.
  final List<Activity> history = [];

  /// The history of one bill, oldest first.
  List<Activity> historyOf(String expenseId) =>
      history.where((a) => a.expenseId == expenseId).toList();

  Expense? expense(String id) => _expenses[id];

  /// The category standing for [id]: the oldest one with the same name, so
  /// two phones that both added "Food" show one category.
  Category? category(String? id) {
    final c = _categories[id];
    if (c == null || c.removed) return null;
    final key = categoryKey(c.name);
    Category best = c;
    for (final o in _categories.values) {
      if (o.removed || categoryKey(o.name) != key) continue;
      if (o.lamport < best.lamport ||
          (o.lamport == best.lamport && o.id.compareTo(best.id) < 0)) {
        best = o;
      }
    }
    return best;
  }

  /// The category of bill [e], if it has one.
  Category? categoryOf(Expense e) => category(e.categoryId);

  /// The group's categories, one per name, sorted by name.
  List<Category> get categories {
    final seen = <String, Category>{};
    for (final c in _categories.values) {
      final best = category(c.id);
      if (best != null) seen[best.id] = best;
    }
    return seen.values.toList()
      ..sort((a, b) => categoryKey(a.name).compareTo(categoryKey(b.name)));
  }

  /// The category called [name], ignoring case and extra spaces.
  Category? categoryNamed(String name) {
    final key = categoryKey(name);
    if (key.isEmpty) return null;
    for (final c in _categories.values) {
      if (!c.removed && categoryKey(c.name) == key) return category(c.id);
    }
    return null;
  }

  /// The ids of every category shown as one with [id], sorted.
  List<String> categoryIdsLike(String id) {
    final best = category(id);
    if (best == null) return const [];
    return [
      for (final c in _categories.values)
        if (category(c.id)?.id == best.id) c.id,
    ]..sort();
  }

  /// How many bills are filed under category [id].
  int categoryUses(String id) => categoryUsage[category(id)?.id] ?? 0;

  /// Bills per category, keyed by the id of the category standing for it.
  /// Counted in one pass, for lists that need the number of every category.
  Map<String, int> get categoryUsage {
    final out = <String, int>{};
    for (final e in expenses) {
      final id = categoryOf(e)?.id;
      if (id != null) out[id] = (out[id] ?? 0) + 1;
    }
    return out;
  }

  /// The categories that have at least one bill, sorted by name. Unused
  /// ones only show in the list of all categories.
  List<Category> get categoriesInUse {
    final usage = categoryUsage;
    return categories.where((c) => usage.containsKey(c.id)).toList();
  }

  /// The categories offered for a bill and as filters, sorted by name. Those
  /// with bills, and those added on the Categories screen that never had
  /// one yet. One whose bills were all moved or deleted is left out.
  List<Category> get categoriesOffered {
    final usage = categoryUsage;
    // Only its own bills count, so merging in a category whose bills are
    // gone does not hide it.
    final fresh = <String>{
      for (final c in _categories.values)
        if (c.listed && !c.used) ?category(c.id)?.id,
    };
    return categories
        .where((c) => usage.containsKey(c.id) || fresh.contains(c.id))
        .toList();
  }

  /// Bills only, without payments between members.
  List<Expense> get bills => expenses.where((e) => !e.settlement).toList();

  /// Payments recorded to settle up.
  List<Expense> get payments => expenses.where((e) => e.settlement).toList();

  /// First and last bill date, payments do not count. Bills dated more
  /// than [plausibleYears] from [now], the app's clock when left out, are
  /// left out too, null when none remain.
  (DateTime, DateTime)? billDateRange({DateTime? now}) {
    final today =
        now ?? DateTime.fromMillisecondsSinceEpoch(GroupReplica.now());
    final dates = [
      for (final b in bills)
        if (isPlausibleDate(b.date, today)) b.date,
    ];
    if (dates.isEmpty) return null;
    return (
      DateTime.fromMillisecondsSinceEpoch(
        dates.reduce((a, b) => a < b ? a : b),
      ),
      DateTime.fromMillisecondsSinceEpoch(
        dates.reduce((a, b) => a > b ? a : b),
      ),
    );
  }

  Iterable<Member> get activeMembers => members.values.where((m) => !m.left);

  List<Expense> get expenses =>
      _expenses.values.where((e) => !e.deleted).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  bool isActiveMember(String id) => members[id]?.left == false;

  /// Bills added before [memberId] joined that do not include them yet.
  /// Only bills split equally count. Adding someone to any other split would
  /// need new parts for everyone. Payments are left out too, they were
  /// between two members only.
  List<Expense> earlierBillsWithout(String memberId) {
    final m = members[memberId];
    if (m == null || m.left) return const [];
    return expenses
        .where(
          (e) =>
              e.addedLamport < m.joinLamport &&
              !e.settlement &&
              e.splitKind == SplitKind.equal &&
              !e.participants.contains(memberId),
        )
        .toList();
  }

  Map<String, int> get balances =>
      netBalances(expenses.map((e) => e.splitInput), members: members.keys);

  List<Transfer> get suggestedTransfers => settleUp(balances);

  /// Whether payment [p] settled the payer up. Judged on the bills and
  /// payments added before it, in the order of the log, so every phone
  /// agrees. A payment settles up when it pays exactly what the payer was
  /// to pay the recipient, or when the payer owes nobody anything after it.
  PaymentResult paymentKind(Expense p) {
    final before = expenses.where(
      (e) =>
          e.addedLamport < p.addedLamport ||
          (e.addedLamport == p.addedLamport && e.id.compareTo(p.id) < 0),
    );
    final balance = netBalances(
      before.map((e) => e.splitInput),
      members: members.keys,
    );
    final to = p.participants.single;
    final pair = settleUp(balance)
        .where((t) => t.from == p.payer && t.to == to)
        .fold(0, (sum, t) => sum + t.amount);
    final owed = -(balance[p.payer] ?? 0);
    if (p.amount == pair || owed == p.amount) {
      return (kind: PaymentKind.settled, open: 0);
    }
    final due = pair > 0 ? pair : owed;
    if (p.amount < due) {
      return (kind: PaymentKind.partial, open: due - p.amount);
    }
    return (kind: PaymentKind.other, open: 0);
  }

  /// Everyone is even and there was something to settle: at least one
  /// bill, so a new, empty group does not count.
  bool get settledUp =>
      bills.isNotEmpty && balances.values.every((v) => v == 0);

  static GroupState fold(String groupId, Iterable<GroupEvent> events) {
    final s = GroupState._(groupId);
    final sorted = events.where((e) => e.groupId == groupId).toList()
      ..sort(GroupEvent.compare);
    for (final e in sorted) {
      if (s._apply(e)) {
        s._record(e);
      } else {
        s.ignored.add(e);
      }
    }
    return s;
  }

  // Set by _apply for the bill and category events, read by _record.
  Expense? _before;
  Expense? _after;
  String? _categoryName0;
  String? _categoryBefore;

  static String? _categoryName(Object? raw) {
    if (raw is! String) return null;
    final name = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty || name.length > maxCategoryLength) return null;
    return name;
  }

  void _record(GroupEvent e) {
    history.add(
      Activity(
        eventId: e.id,
        type: e.type,
        author: e.author,
        timestamp: e.timestamp,
        before: _before,
        after: _after,
        relays: e.type == EventType.groupSettings
            ? List.unmodifiable(nostrRelays)
            : null,
        invitedBy: e.type == EventType.memberJoined
            ? e.body['invitedBy'] as String?
            : null,
        lightningAddress:
            e.type == EventType.memberRenamed &&
                e.body.containsKey('lightningAddress')
            ? members[e.author]?.lightningAddress ?? ''
            : null,
        subject: _managedEvents.contains(e.type)
            ? e.body['memberId'] as String?
            : null,
        guardian: e.body['guardian'] is String
            ? e.body['guardian'] as String
            : null,
        categoryName: _categoryName0,
        categoryBefore: _categoryBefore,
      ),
    );
    _before = null;
    _after = null;
    _categoryName0 = null;
    _categoryBefore = null;
  }

  static const _managedEvents = {
    EventType.memberManaged,
    EventType.managedRenamed,
    EventType.guardianAdded,
    EventType.guardianRemoved,
    EventType.handoverOffered,
    EventType.memberClaimed,
  };

  /// The icon and colour of a groupCreated or groupStyled entry.
  ///
  /// A groupStyled entry of this version lists in changed what it changes,
  /// so that an icon and a colour set on two phones at the same time both
  /// stay. It still carries the whole look for older versions. Without
  /// icon or color it sets that part back to automatic. An icon or colour
  /// this version doesn't know counts as automatic too.
  ///
  /// Entries without changed set both. One of 0.6.0 names a kind instead
  /// of an icon. Its group keeps the kind's icon and, without a colour of
  /// its own, the kind's colour, both now as if picked. The kind Other
  /// leaves the icon as it is, since 0.6.0 shows every group with an icon
  /// of this version as Other and writes that back with a new colour.
  void _style(Map<String, dynamic> b) {
    final changed = b['changed'];
    final only = changed is List ? changed.whereType<String>().toSet() : null;
    if (only == null) {
      final kind = GroupType.named(b['type']);
      pickedIcon = b.containsKey('icon')
          ? groupIconNamed(b['icon'])?.id
          : kindIcon(kind) ?? pickedIcon;
      pickedColor = GroupColor.named(b['color']) ?? kind.defaultColor;
      return;
    }
    if (only.contains(styleIcon)) pickedIcon = groupIconNamed(b['icon'])?.id;
    if (only.contains(styleColor)) pickedColor = GroupColor.named(b['color']);
  }

  /// The parts a groupStyled entry can list in changed.
  static const styleIcon = 'icon', styleColor = 'color';

  bool _apply(GroupEvent e) {
    final b = e.body;
    switch (e.type) {
      case EventType.memberClaimed:
        return _claim(e);
      case EventType.groupCreated:
        if (creator != null) return false;
        creator = e.author;
        name = b['name'] as String? ?? '';
        currency = b['currency'] as String? ?? 'EUR';
        // A new group carries its icon and colour here. Later groupStyled
        // entries still change them.
        _style(b);
        members[e.author] = Member(
          id: e.author,
          name: b['memberName'] as String? ?? '',
          joinedAt: e.timestamp,
        )..lightningAddress = _lightningFrom(b, null);
        return true;
      case EventType.memberJoined:
        final inviter = b['invitedBy'] as String?;
        if (inviter == null || !isActiveMember(inviter)) return false;
        if (members[inviter]!.managed) return false;
        if (isActiveMember(e.author)) return false;
        final existing = members[e.author];
        if (existing != null) {
          existing
            ..left = false
            ..name = b['name'] as String? ?? existing.name
            ..invitedBy = inviter
            ..joinLamport = e.lamport
            ..lightningAddress = _lightningFrom(b, existing.lightningAddress);
        } else {
          members[e.author] = Member(
            id: e.author,
            name: b['name'] as String? ?? '',
            joinedAt: e.timestamp,
            invitedBy: inviter,
            joinLamport: e.lamport,
          )..lightningAddress = _lightningFrom(b, null);
        }
        return true;
      default:
        break;
    }

    // Everything below needs an active member as author.
    if (!isActiveMember(e.author)) return false;
    switch (e.type) {
      case EventType.groupRenamed:
        name = b['name'] as String? ?? name;
        return true;
      case EventType.groupStyled:
        _style(b);
        return true;
      case EventType.groupPictureSet:
        // One that is too big or broken leaves the picture as it was.
        picture = GroupPicture.fromBody(b) ?? picture;
        return true;
      case EventType.groupPictureRemoved:
        picture = null;
        return true;
      case EventType.groupSettings:
        final relays = b['nostrRelays'];
        if (relays is List) {
          relaysKnown = true;
          nostrRelays = relays
              .whereType<String>()
              .where((r) => r.startsWith('wss://'))
              .toList();
        }
        return true;
      case EventType.memberRenamed:
        final m = members[e.author]!;
        // Profile changes carry the name too, so older versions that only
        // read the name keep it.
        m.name = b['name'] as String? ?? m.name;
        m.lightningAddress = _lightningFrom(b, m.lightningAddress);
        return true;
      case EventType.memberLeft:
        members[e.author]!.left = true;
        // Whoever leaves stops managing, so coming back does not bring the
        // right back. Only a last guardian keeps it, or nobody could act
        // for the person any more.
        for (final m in members.values) {
          if (!m.managed || !m.guardians.contains(e.author)) continue;
          if (!m.guardians.any(isActiveMember)) continue;
          m.guardians.remove(e.author);
          m.handoverHashes.removeWhere((_, by) => by == e.author);
        }
        return true;
      case EventType.memberManaged:
        final id = b['memberId'];
        final name = (b['name'] as String? ?? '').trim();
        if (id is! String || !isManagedMemberId(id) || name.isEmpty) {
          return false;
        }
        if (members.containsKey(id) || _claimedBy.containsKey(id)) {
          return false;
        }
        if (members[e.author]!.managed) return false;
        members[id] = Member(
          id: id,
          name: name,
          joinedAt: e.timestamp,
          invitedBy: e.author,
          joinLamport: e.lamport,
          managed: true,
        )..guardians.add(e.author);
        return true;
      case EventType.managedRenamed:
        final id = b['memberId'];
        final name = (b['name'] as String? ?? '').trim();
        if (id is! String || name.isEmpty || !isGuardian(id, e.author)) {
          return false;
        }
        members[id]!.name = name;
        return true;
      case EventType.guardianAdded:
        final id = b['memberId'];
        final guardian = b['guardian'];
        if (id is! String || guardian is! String) return false;
        if (!isGuardian(id, e.author) || !isActiveMember(guardian)) {
          return false;
        }
        final m = members[id]!;
        if (members[guardian]!.managed || m.guardians.contains(guardian)) {
          return false;
        }
        m.guardians.add(guardian);
        return true;
      case EventType.guardianRemoved:
        // A guardian steps down or removes another guardian. Only the
        // right to act for the person goes, and at least one active
        // guardian always stays.
        final id = b['memberId'];
        final guardian = b['guardian'];
        if (id is! String || guardian is! String) return false;
        if (!isGuardian(id, e.author)) return false;
        final m = members[id]!;
        if (!m.guardians.contains(guardian)) return false;
        if (isActiveMember(guardian) &&
            m.guardians.where(isActiveMember).length < 2) {
          return false;
        }
        m.guardians.remove(guardian);
        m.handoverHashes.removeWhere((_, by) => by == guardian);
        return true;
      case EventType.handoverOffered:
        final id = b['memberId'];
        final hash = b['tokenHash'];
        if (id is! String || hash is! String || hash.length != 64) {
          return false;
        }
        if (!isGuardian(id, e.author)) return false;
        members[id]!.handoverHashes
          ..clear()
          ..[hash] = e.author;
        return true;
      case EventType.categoryCreated:
        final id = b['categoryId'];
        final name = _categoryName(b['name']);
        if (id is! String || id.isEmpty || id.length > 64 || name == null) {
          return false;
        }
        if (_categories.containsKey(id)) return false;
        _categories[id] = Category(
          id: id,
          name: name,
          lamport: e.lamport,
          listed: b['listed'] == true,
        );
        _categoryName0 = name;
        return true;
      case EventType.categoryRenamed:
        final c = _categories[b['categoryId']];
        final name = _categoryName(b['name']);
        // A removed category stays removed, also when a phone that had not
        // seen the removal renames or merges it.
        if (c == null || c.removed || name == null) return false;
        _categoryBefore = category(c.id)!.name;
        // Every category sharing the old name is renamed, so same-named
        // ones stay one. Renaming to another category's name merges them.
        final key = categoryKey(c.name);
        for (final o in _categories.values) {
          if (!o.removed && categoryKey(o.name) == key) o.name = name;
        }
        _categoryName0 = name;
        return true;
      case EventType.categoryRemoved:
        final c = _categories[b['categoryId']];
        if (c == null || c.removed) return false;
        _categoryName0 = category(c.id)!.name;
        // The categories the remover saw under its name, as they show as
        // one. One that another phone merged into it meanwhile stays, and
        // so does the category this one was merged into meanwhile. Bills
        // keep pointing at removed ones and so have no category, also ones
        // added later by a phone that had not seen the removal.
        final seen = b['categoryIds'];
        if (seen is List) {
          c.removed = true;
          for (final id in seen) {
            if (id is String) _categories[id]?.removed = true;
          }
        } else {
          final key = categoryKey(c.name);
          for (final o in _categories.values) {
            if (categoryKey(o.name) == key) o.removed = true;
          }
        }
        return true;
      case EventType.expenseAdded:
        final id = b['expenseId'] as String?;
        if (id == null || _expenses.containsKey(id)) return false;
        final exp = _readExpense(id, b, e.author, e.lamport);
        if (exp == null) return false;
        _expenses[id] = exp;
        _categories[exp.categoryId]?.used = true;
        _after = exp;
        return true;
      case EventType.expenseEdited:
        final exp = _expenses[b['expenseId']];
        if (exp == null || exp.deleted) return false;
        final updated = _readExpense(
          exp.id,
          {
            'title': exp.title,
            'amount': exp.amount,
            'payer': exp.payer,
            'participants': exp.participants,
            'date': exp.date,
            'category': exp.categoryId,
            // Keep how the bill is split unless the edit says how, or
            // changes who takes part. New participants without a new split
            // are split equally. Exact amounts also need the same total.
            // Older versions always send percentages, so their edits
            // replace exact amounts and shares too.
            if (!_saysSplit(b) && !b.containsKey('participants')) ...{
              'percentages': exp.percentages,
              'shares': exp.weights,
              if (!b.containsKey('amount')) 'amounts': exp.exactAmounts,
            },
            ...b,
            // Whether it is a payment is fixed when it is added.
            'settlement': exp.settlement,
          },
          exp.createdBy,
          exp.addedLamport,
        );
        // A payment stays one, between the payer and one recipient.
        if (updated == null || updated.settlement != exp.settlement) {
          return false;
        }
        _expenses[exp.id] = updated;
        _categories[updated.categoryId]?.used = true;
        _before = exp;
        _after = updated;
        return true;
      case EventType.expenseDeleted:
        final exp = _expenses[b['expenseId']];
        if (exp == null || exp.deleted) return false;
        exp.deleted = true;
        _before = exp;
        return true;
      case EventType.groupCreated:
      case EventType.memberJoined:
      case EventType.memberClaimed:
        return false;
    }
  }

  /// A person takes over their managed member with their own key. Their
  /// bills, balance and place in the group become the author's, and the
  /// managed member is gone. Needs a token a guardian showed, so nobody
  /// else can claim them, and works once.
  bool _claim(GroupEvent e) {
    final b = e.body;
    final id = b['memberId'];
    final token = b['token'];
    if (id is! String || token is! String) return false;
    final m = members[id];
    if (m == null || !m.managed || m.left) return false;
    if (!m.handoverHashes.containsKey(handoverTokenHash(token))) return false;
    // Only a key new to the group: merging a former member's bills with the
    // managed member's would change other people's shares.
    if (members.containsKey(e.author)) return false;
    final name = (b['name'] as String? ?? '').trim();
    final claimer = Member(id: e.author, name: '', joinedAt: e.timestamp)
      ..name = name.isEmpty ? m.name : name
      ..invitedBy = m.invitedBy
      ..joinLamport = m.joinLamport
      ..claimedFrom = id
      ..lightningAddress = _lightningFrom(b, null);
    members.remove(id);
    members[e.author] = claimer;
    _claimedBy[id] = e.author;
    for (final x in _versions) {
      _moveTo(x);
    }
    return true;
  }

  /// Points every member id in [x] at whoever stands for it now.
  void _moveTo(Expense x) {
    x.payer = resolve(x.payer);
    x.participants = x.participants.map(resolve).toSet().toList()..sort();
    Map<String, int>? move(Map<String, int>? p) {
      if (p == null) return null;
      final moved = <String, int>{};
      p.forEach((k, v) => moved[resolve(k)] = (moved[resolve(k)] ?? 0) + v);
      return moved;
    }

    x.percentages = move(x.percentages);
    x.exactAmounts = move(x.exactAmounts);
    x.weights = move(x.weights);
  }

  static bool _saysSplit(Map<String, Object?> b) =>
      b.containsKey('percentages') ||
      b.containsKey('amounts') ||
      b.containsKey('shares');

  /// A positive whole number per participant, merged by whoever stands for
  /// each id now. Null when [raw] is missing, and [invalid] when it is not
  /// one positive number for each of [people].
  Map<String, int>? _perPerson(Object? raw, Set<String> people) {
    if (raw is! Map) return null;
    final out = <String, int>{};
    for (final entry in raw.entries) {
      final v = entry.value;
      if (entry.key is! String || v is! int || v <= 0) return _invalid;
      final who = resolve(entry.key as String);
      out[who] = (out[who] ?? 0) + v;
    }
    if (out.length != people.length || !people.every(out.containsKey)) {
      return _invalid;
    }
    return out;
  }

  static const Map<String, int> _invalid = {};

  Expense? _readExpense(
    String id,
    Map<String, Object?> b,
    String createdBy,
    int addedLamport,
  ) {
    final amount = b['amount'];
    final rawPayer = b['payer'];
    final payer = rawPayer is String ? resolve(rawPayer) : null;
    final participants = (b['participants'] as List?)?.whereType<String>().map(
      resolve,
    );
    if (amount is! int || amount <= 0) return null;
    if (payer == null || !members.containsKey(payer)) return null;
    if (participants == null || participants.isEmpty) return null;
    if (!participants.every(members.containsKey)) return null;
    final people = participants.toSet();
    // Exact amounts win over shares, and both over percentages, which come
    // along with them only for older versions.
    Map<String, int>? exactAmounts;
    Map<String, int>? weights;
    Map<String, int>? percentages;
    for (final key in ['amounts', 'shares', 'percentages']) {
      final raw = b[key];
      if (raw == null) continue;
      final parts = _perPerson(raw, people);
      if (parts == null || identical(parts, _invalid)) return null;
      final sum = parts.values.fold(0, (a, v) => a + v);
      switch (key) {
        case 'amounts':
          if (sum != amount) return null;
          exactAmounts = parts;
        case 'shares':
          weights = parts;
        case 'percentages':
          if (sum != fullShare) return null;
          percentages = parts;
      }
      break;
    }
    final settlement =
        b['settlement'] == true &&
        people.length == 1 &&
        percentages == null &&
        exactAmounts == null &&
        weights == null;
    final category = b['category'];
    final exp = Expense(
      id: id,
      title: b['title'] as String? ?? '',
      amount: amount,
      payer: payer,
      participants: participants.toSet().toList()..sort(),
      date: b['date'] as int? ?? 0,
      createdBy: createdBy,
      addedLamport: addedLamport,
      percentages: percentages,
      exactAmounts: exactAmounts,
      weights: weights,
      settlement: settlement,
      categoryId: !settlement && category is String && category.isNotEmpty
          ? category
          : null,
    );
    _versions.add(exp);
    return exp;
  }
}
