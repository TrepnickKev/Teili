import '../core/events.dart';
import '../core/group_replica.dart';
import '../l10n/app_localizations.dart';
import '../ui/format.dart';

/// What other members changed in a group, worded for a notification.
class GroupNews {
  const GroupNews(this.groupName, this.lines, this.eventIds, this.body);
  final String groupName;

  /// One line per change worth telling, oldest first.
  final List<String> lines;

  /// Every new event that applies, so the same change is not announced
  /// twice.
  final Set<String> eventIds;

  /// The notification text: the single line, or all of them counted.
  final String body;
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
  AppLocalizations l,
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
    final who = s.members[e.author]?.name ?? l.commonSomeone;
    final b = e.body;
    switch (e.type) {
      case EventType.expenseAdded:
        final exp = s.expense(b['expenseId'] as String? ?? '');
        if (exp != null && exp.settlement) {
          lines.add(
            l.activityPaid(
              s.members[exp.payer]?.name ?? '?',
              s.members[exp.participants.single]?.name ?? '?',
              formatMoney(exp.amount, s.currency, l),
            ),
          );
          continue;
        }
        final amount = b['amount'];
        final title = b['title'] as String? ?? l.newsABill;
        lines.add(
          amount is int
              ? l.newsAddedAmount(
                  who,
                  title,
                  formatMoney(amount, s.currency, l),
                )
              : l.newsAdded(who, title),
        );
      case EventType.expenseEdited:
        lines.add(l.newsChangedBill(who));
      case EventType.expenseDeleted:
        lines.add(l.newsDeletedBill(who));
      case EventType.memberJoined:
        lines.add(l.activityJoined(who));
      case EventType.memberLeft:
        lines.add(l.activityLeft(who));
      case EventType.memberClaimed:
        lines.add(l.activityClaimed(who));
      // Only the guardian added or removed is told.
      case EventType.guardianAdded when b['guardian'] == me:
        lines.add(
          l.newsGuardianAdded(
            who,
            s.member(b['memberId'] as String? ?? '')?.name ?? l.commonSomeone,
          ),
        );
      case EventType.guardianRemoved when b['guardian'] == me:
        lines.add(
          l.newsGuardianRemoved(
            who,
            s.member(b['memberId'] as String? ?? '')?.name ?? l.commonSomeone,
          ),
        );
      default:
        break;
    }
  }
  final ids = {for (final e in valid) e.id};
  if (ids.isEmpty) return null;
  final body = lines.length == 1
      ? lines.single
      : l.newsChanges(lines.length, lines.join('; '));
  return GroupNews(s.name, lines, ids, body);
}
