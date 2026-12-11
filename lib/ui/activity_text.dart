import '../core/lightning.dart';
import '../core/events.dart';
import '../core/group_state.dart';
import '../l10n/app_localizations.dart';
import 'format.dart';

/// Words a history entry, e.g. "Bob added Dinner (45.00 EUR)".
String describeActivity(Activity a, GroupState s, AppLocalizations l) {
  final who = s.members[a.author]?.name ?? l.commonSomeone;
  final cur = s.currency;
  switch (a.type) {
    case EventType.groupCreated:
      return l.activityCreatedGroup(who);
    case EventType.groupRenamed:
      return l.activityRenamedGroup(who);
    case EventType.memberJoined:
      final inviter = s.members[a.invitedBy]?.name;
      return inviter == null
          ? l.activityJoined(who)
          : l.activityJoinedInvited(who, inviter);
    case EventType.memberRenamed:
      final address = a.lightningAddress;
      if (address == null) return l.activityChangedName(who);
      return address.isEmpty
          ? l.activityRemovedLightning(who)
          : l.activitySetLightning(who, shortPayTarget(address));
    case EventType.memberLeft:
      return l.activityLeft(who);
    case EventType.groupSettings:
      return (a.relays ?? const []).isEmpty
          ? l.activitySyncWlan(who)
          : l.activitySyncNostr(who);
    case EventType.expenseAdded:
      final e = a.after!;
      if (e.settlement) {
        final from = s.members[e.payer]?.name ?? '?';
        final to = s.members[e.participants.single]?.name ?? '?';
        return l.activityPaid(from, to, formatMoney(e.amount, cur, l));
      }
      return l.activityAdded(who, e.title, formatMoney(e.amount, cur, l));
    case EventType.expenseDeleted:
      final e = a.before!;
      return l.activityDeleted(who, e.title, formatMoney(e.amount, cur, l));
    case EventType.expenseEdited:
      final changes = billChanges(a.before!, a.after!, s, l);
      final title = a.after!.title;
      return changes.isEmpty
          ? l.activityEdited(who, title)
          : l.activityEditedChanges(who, title, changes.join(', '));
  }
}

/// What an edit changed, e.g. ["amount 40.00 to 45.00 EUR"].
List<String> billChanges(
  Expense before,
  Expense after,
  GroupState s,
  AppLocalizations l,
) {
  final out = <String>[];
  if (before.title != after.title) out.add(l.changeRenamedFrom(before.title));
  if (before.amount != after.amount) {
    out.add(
      l.changeAmount(
        formatMoney(before.amount, '', l).trim(),
        formatMoney(after.amount, s.currency, l),
      ),
    );
  }
  if (before.payer != after.payer) {
    out.add(l.changePaidBy(s.members[after.payer]?.name ?? '?'));
  }
  final removed = {...before.participants}.difference({...after.participants});
  final added = {...after.participants}.difference({...before.participants});
  String names(Iterable<String> ids) =>
      ids.map((id) => s.members[id]?.name ?? '?').join(', ');
  if (added.isNotEmpty) out.add(l.changeAdded(names(added)));
  if (removed.isNotEmpty) out.add(l.changeRemoved(names(removed)));
  final splitBefore = before.percentages;
  final splitAfter = after.percentages;
  if ((splitBefore == null) != (splitAfter == null)) {
    out.add(
      splitAfter == null ? l.changeSplitEqually : l.changeSplitByPercentage,
    );
  } else if (splitBefore != null &&
      splitAfter != null &&
      splitBefore.entries.any((e) => splitAfter[e.key] != e.value)) {
    out.add(l.changeNewPercentages);
  }
  if (_dayKey(before.date) != _dayKey(after.date)) {
    out.add(
      l.changeDate(
        formatDay(DateTime.fromMillisecondsSinceEpoch(after.date), l),
      ),
    );
  }
  return out;
}

int _dayKey(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return d.year * 10000 + d.month * 100 + d.day;
}
