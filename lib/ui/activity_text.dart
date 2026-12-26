import '../core/lightning.dart';
import '../core/events.dart';
import '../core/group_state.dart';
import '../core/split.dart' show SplitKind;
import '../l10n/app_localizations.dart';
import '../state/app_controller.dart' show settledWithLightningTitle;
import 'format.dart';

/// How a bill or payment is named on screen. A payment stored without a
/// title was left as suggested, so each phone says it in its own language.
String expenseTitle(Expense e, GroupState s, AppLocalizations l) {
  if (!e.settlement) return e.title;
  if (e.title == settledWithLightningTitle) return l.billSettledWithLightning;
  if (e.title.isNotEmpty) return e.title;
  return l.billSettlement(
    s.members[e.payer]?.name ?? '?',
    s.members[e.participants.single]?.name ?? '?',
  );
}

/// Who shares a bill. One person is named, more are counted, and any split
/// but an equal one says how.
String billSplitText(Expense e, GroupState s, AppLocalizations l) {
  if (e.participants.length == 1) {
    return l.billForOne(s.members[e.participants.single]?.name ?? '?');
  }
  return switch (e.splitKind) {
    SplitKind.equal => l.billSplitWays(e.participants.length),
    SplitKind.percentage => l.billSplitByPercentage,
    SplitKind.exact => l.billSplitUnequally,
    SplitKind.shares => l.billSplitByShares,
  };
}

/// Words a history entry, e.g. "Bob added Dinner (45.00 EUR)".
String describeActivity(Activity a, GroupState s, AppLocalizations l) {
  final who = s.members[a.author]?.name ?? l.commonSomeone;
  final subject = s.member(a.subject ?? '')?.name ?? l.commonSomeone;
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
      return l.activityDeleted(
        who,
        expenseTitle(e, s, l),
        formatMoney(e.amount, cur, l),
      );
    case EventType.memberManaged:
      return l.activityAddedManaged(who, subject);
    case EventType.managedRenamed:
      return l.activityRenamedManaged(who, subject);
    case EventType.guardianAdded:
      return l.activityGuardianAdded(
        who,
        s.member(a.guardian ?? '')?.name ?? l.commonSomeone,
        subject,
      );
    case EventType.guardianRemoved:
      final guardian = a.guardian;
      if (guardian == null || guardian == a.author) {
        return l.activityGuardianRemoved(who, subject);
      }
      return l.activityGuardianRemovedBy(
        who,
        s.member(guardian)?.name ?? l.commonSomeone,
        subject,
      );
    case EventType.handoverOffered:
      return l.activityHandover(who, subject);
    case EventType.memberClaimed:
      return l.activityClaimed(who);
    case EventType.categoryCreated:
      return l.activityCategoryAdded(who, a.categoryName ?? '');
    case EventType.categoryRenamed:
      return l.activityCategoryRenamed(
        who,
        a.categoryBefore ?? '',
        a.categoryName ?? '',
      );
    case EventType.categoryRemoved:
      return l.activityCategoryRemoved(who, a.categoryName ?? '');
    case EventType.groupStyled:
      return l.activityGroupStyled(who);
    case EventType.groupPictureSet:
      return l.activityGroupPictureSet(who);
    case EventType.groupPictureRemoved:
      return l.activityGroupPictureRemoved(who);
    case EventType.expenseEdited:
      final changes = billChanges(a.before!, a.after!, s, l);
      final title = expenseTitle(a.after!, s, l);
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
  if (before.title != after.title) {
    out.add(l.changeRenamedFrom(expenseTitle(before, s, l)));
  }
  if (before.amount != after.amount) {
    out.add(
      l.changeAmount(
        formatMoney(before.amount, '', l).trim(),
        formatMoney(after.amount, s.currency, l),
      ),
    );
  }
  final catBefore = s.categoryOf(before)?.id;
  final catAfter = s.categoryOf(after);
  if (catBefore != catAfter?.id) {
    out.add(
      catAfter == null ? l.changeNoCategory : l.changeCategory(catAfter.name),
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
  final kind = after.splitKind;
  if (before.splitKind != kind) {
    out.add(switch (kind) {
      SplitKind.equal => l.changeSplitEqually,
      SplitKind.percentage => l.changeSplitByPercentage,
      SplitKind.exact => l.changeSplitUnequally,
      SplitKind.shares => l.changeSplitByShares,
    });
  } else {
    bool differ(Map<String, int>? a, Map<String, int>? b) =>
        a != null && b != null && a.entries.any((e) => b[e.key] != e.value);
    if (differ(before.percentages, after.percentages)) {
      out.add(l.changeNewPercentages);
    } else if (differ(before.exactAmounts, after.exactAmounts)) {
      out.add(l.changeNewAmounts);
    } else if (differ(before.weights, after.weights)) {
      out.add(l.changeNewShares);
    }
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
