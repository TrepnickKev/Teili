import 'events.dart';
import 'lightning.dart';
import 'split.dart';

class Member {
  Member({
    required this.id,
    required this.name,
    required this.joinedAt,
    this.invitedBy,
    this.joinLamport = 0,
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
}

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
    this.settlement = false,
  });
  final String id;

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

  /// ms since epoch, as entered by the user.
  int date;
  final String createdBy;
  bool deleted = false;

  SplitInput get splitInput => SplitInput(
    amount: amount,
    payer: payer,
    participants: participants,
    percentages: percentages,
  );
}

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

  /// Relays for Nostr Relay sync; empty means Wi-Fi only.
  List<String> nostrRelays = const [];

  /// Whether a settings entry has set [nostrRelays] yet. Until then an
  /// empty list only means that entry has not arrived.
  bool relaysKnown = false;
  final Map<String, Member> members = {};
  final Map<String, Expense> _expenses = {};

  /// Events that were skipped as invalid (useful for debugging).
  final List<GroupEvent> ignored = [];

  /// Everything that happened, oldest first.
  final List<Activity> history = [];

  /// The history of one bill, oldest first.
  List<Activity> historyOf(String expenseId) =>
      history.where((a) => a.expenseId == expenseId).toList();

  Expense? expense(String id) => _expenses[id];

  /// Bills only, without payments between members.
  List<Expense> get bills => expenses.where((e) => !e.settlement).toList();

  /// Payments recorded to settle up.
  List<Expense> get payments => expenses.where((e) => e.settlement).toList();

  /// First and last bill date; payments do not count.
  (DateTime, DateTime)? get billDateRange {
    final bills = this.bills;
    if (bills.isEmpty) return null;
    final dates = bills.map((e) => e.date);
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
  /// Bills split by percentage are left out: adding someone to them would
  /// need new percentages for everyone. Payments are left out too: they
  /// were between two members only.
  List<Expense> earlierBillsWithout(String memberId) {
    final m = members[memberId];
    if (m == null || m.left) return const [];
    return expenses
        .where(
          (e) =>
              e.addedLamport < m.joinLamport &&
              !e.settlement &&
              e.percentages == null &&
              !e.participants.contains(memberId),
        )
        .toList();
  }

  Map<String, int> get balances =>
      netBalances(expenses.map((e) => e.splitInput), members: members.keys);

  List<Transfer> get suggestedTransfers => settleUp(balances);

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

  // Set by _apply for the bill events, read by _record.
  Expense? _before;
  Expense? _after;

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
      ),
    );
    _before = null;
    _after = null;
  }

  bool _apply(GroupEvent e) {
    final b = e.body;
    switch (e.type) {
      case EventType.groupCreated:
        if (creator != null) return false;
        creator = e.author;
        name = b['name'] as String? ?? '';
        currency = b['currency'] as String? ?? 'EUR';
        members[e.author] = Member(
          id: e.author,
          name: b['memberName'] as String? ?? '',
          joinedAt: e.timestamp,
        )..lightningAddress = _lightningFrom(b, null);
        return true;
      case EventType.memberJoined:
        final inviter = b['invitedBy'] as String?;
        if (inviter == null || !isActiveMember(inviter)) return false;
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
        return true;
      case EventType.expenseAdded:
        final id = b['expenseId'] as String?;
        if (id == null || _expenses.containsKey(id)) return false;
        final exp = _readExpense(id, b, e.author, e.lamport);
        if (exp == null) return false;
        _expenses[id] = exp;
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
            // Keep the percentages unless the participants change; new
            // participants without new percentages are split equally.
            if (!b.containsKey('participants')) 'percentages': exp.percentages,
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
        return false;
    }
  }

  Expense? _readExpense(
    String id,
    Map<String, Object?> b,
    String createdBy,
    int addedLamport,
  ) {
    final amount = b['amount'];
    final payer = b['payer'];
    final participants = (b['participants'] as List?)?.whereType<String>();
    if (amount is! int || amount <= 0) return null;
    if (payer is! String || !members.containsKey(payer)) return null;
    if (participants == null || participants.isEmpty) return null;
    if (!participants.every(members.containsKey)) return null;
    final people = participants.toSet();
    Map<String, int>? percentages;
    final raw = b['percentages'];
    if (raw != null) {
      if (raw is! Map) return null;
      percentages = {};
      for (final entry in raw.entries) {
        final v = entry.value;
        if (entry.key is! String || v is! int || v <= 0) return null;
        percentages[entry.key as String] = v;
      }
      if (percentages.length != people.length ||
          !people.every(percentages.containsKey) ||
          percentages.values.fold(0, (a, v) => a + v) != fullShare) {
        return null;
      }
    }
    return Expense(
      id: id,
      title: b['title'] as String? ?? '',
      amount: amount,
      payer: payer,
      participants: participants.toSet().toList()..sort(),
      date: b['date'] as int? ?? 0,
      createdBy: createdBy,
      addedLamport: addedLamport,
      percentages: percentages,
      settlement:
          b['settlement'] == true && people.length == 1 && percentages == null,
    );
  }
}
