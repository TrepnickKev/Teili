import '../core/events.dart';
import '../core/group_replica.dart';
import '../ui/format.dart';

/// What other members changed in a group, worded for a notification.
class GroupNews {
  const GroupNews(this.groupName, this.lines, this.eventIds);
  final String groupName;

  /// One line per change worth telling, oldest first.
  final List<String> lines;

  /// Every new event that applies, so the same change is not announced
  /// twice.
  final Set<String> eventIds;

  String get body => lines.length == 1
      ? lines.single
      : '${lines.length} changes: ${lines.join('; ')}';
}

/// Compares [remote] (fetched from the relays) with what this phone has
/// stored for [local] and words the changes made by other members. Returns
/// null when there is nothing new to tell. Nothing is saved: the app merges
/// the same entries itself the next time it syncs.
Future<GroupNews?> newsFor(
  GroupReplica local,
  List<GroupEvent> remote,
  String me,
  Set<String> alreadyNotified,
) async {
  final known = {for (final e in local.events) e.id};
  final unseen = remote
      .where(
        (e) =>
            !known.contains(e.id) &&
            !alreadyNotified.contains(e.id) &&
            e.author != me,
      )
      .toList();
  if (unseen.isEmpty) return null;
  // Merge everything fetched, not only the unseen entries: an unseen bill
  // edit may depend on a bill this phone was told about but never stored.
  final merged = GroupReplica.fromJson(local.toJson());
  await merged.merge(remote);
  final s = merged.state;
  final ignored = {for (final e in s.ignored) e.id};
  final accepted = {for (final e in merged.events) e.id};
  // Entries that do not apply yet stay unannounced, so they can still be
  // told once what they depend on arrives.
  final valid =
      unseen
          .where((e) => accepted.contains(e.id) && !ignored.contains(e.id))
          .toList()
        ..sort(GroupEvent.compare);
  final lines = <String>[];
  for (final e in valid) {
    final who = s.members[e.author]?.name ?? 'Someone';
    final b = e.body;
    switch (e.type) {
      case EventType.expenseAdded:
        final amount = b['amount'];
        final money = amount is int
            ? ' (${formatMoney(amount, s.currency)})'
            : '';
        lines.add('$who added ${b['title'] ?? 'a bill'}$money');
      case EventType.expenseEdited:
        lines.add('$who changed a bill');
      case EventType.expenseDeleted:
        lines.add('$who deleted a bill');
      case EventType.memberJoined:
        lines.add('$who joined');
      case EventType.memberLeft:
        lines.add('$who left');
      default:
        break;
    }
  }
  final ids = {for (final e in valid) e.id};
  if (ids.isEmpty) return null;
  return GroupNews(s.name, lines, ids);
}
