import '../core/events.dart';
import '../core/group_state.dart';
import 'format.dart';

/// Words a history entry, e.g. "Bob added Dinner (45.00 EUR)".
String describeActivity(Activity a, GroupState s) {
  final who = s.members[a.author]?.name ?? 'Someone';
  final cur = s.currency;
  switch (a.type) {
    case EventType.groupCreated:
      return '$who created the group';
    case EventType.groupRenamed:
      return '$who renamed the group';
    case EventType.memberJoined:
      final inviter = s.members[a.invitedBy]?.name;
      return inviter == null
          ? '$who joined'
          : '$who joined, invited by $inviter';
    case EventType.memberRenamed:
      final address = a.lightningAddress;
      if (address == null) return '$who changed their name';
      return address.isEmpty
          ? '$who removed their Lightning address'
          : '$who set their Lightning address to $address';
    case EventType.memberLeft:
      return '$who left';
    case EventType.groupSettings:
      return (a.relays ?? const []).isEmpty
          ? '$who set sync to WLAN Only'
          : '$who set sync to Nostr Relay';
    case EventType.expenseAdded:
      final e = a.after!;
      if (e.settlement) {
        final from = s.members[e.payer]?.name ?? '?';
        final to = s.members[e.participants.single]?.name ?? '?';
        return '$from paid $to ${formatMoney(e.amount, cur)}';
      }
      return '$who added ${e.title} (${formatMoney(e.amount, cur)})';
    case EventType.expenseDeleted:
      final e = a.before!;
      return '$who deleted ${e.title} (${formatMoney(e.amount, cur)})';
    case EventType.expenseEdited:
      final changes = billChanges(a.before!, a.after!, s);
      final title = a.after!.title;
      return changes.isEmpty
          ? '$who edited $title'
          : '$who edited $title: ${changes.join(', ')}';
  }
}

/// What an edit changed, e.g. ["amount 40.00 to 45.00 EUR"].
List<String> billChanges(Expense before, Expense after, GroupState s) {
  final out = <String>[];
  if (before.title != after.title) out.add('renamed from ${before.title}');
  if (before.amount != after.amount) {
    out.add(
      'amount ${formatMoney(before.amount, '').trim()} to '
      '${formatMoney(after.amount, s.currency)}',
    );
  }
  if (before.payer != after.payer) {
    out.add('paid by ${s.members[after.payer]?.name ?? '?'}');
  }
  final removed = {...before.participants}.difference({...after.participants});
  final added = {...after.participants}.difference({...before.participants});
  String names(Iterable<String> ids) =>
      ids.map((id) => s.members[id]?.name ?? '?').join(', ');
  if (added.isNotEmpty) out.add('added ${names(added)}');
  if (removed.isNotEmpty) out.add('removed ${names(removed)}');
  final splitBefore = before.percentages;
  final splitAfter = after.percentages;
  if ((splitBefore == null) != (splitAfter == null)) {
    out.add(splitAfter == null ? 'split equally' : 'split by percentage');
  } else if (splitBefore != null &&
      splitAfter != null &&
      splitBefore.entries.any((e) => splitAfter[e.key] != e.value)) {
    out.add('new percentages');
  }
  if (_dayKey(before.date) != _dayKey(after.date)) {
    out.add(
      'date ${formatDay(DateTime.fromMillisecondsSinceEpoch(after.date))}',
    );
  }
  return out;
}

int _dayKey(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return d.year * 10000 + d.month * 100 + d.day;
}
