import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../state/app_controller.dart';
import 'activity_text.dart' show billSplitText;
import 'format.dart';

/// Asks whether [memberId] should share bills added before they joined.
/// All such bills are ticked by default. Either answer marks the question
/// as handled on this phone; ticked bills are re-split via bill edits, which
/// sync to every member.
Future<void> showEarlierBillsDialog(
  BuildContext context,
  AppController app,
  String groupId,
  String memberId, {
  bool justJoined = false,
}) async {
  final g = app.group(groupId);
  if (g == null) return;
  final l = AppLocalizations.of(context)!;
  final s = g.state;
  final bills = s.earlierBillsWithout(memberId);
  final name = s.members[memberId]?.name ?? l.earlierNewMember;
  if (bills.isEmpty) return;
  final selected = {for (final b in bills) b.id};
  final include = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(
          justJoined ? l.earlierJoinedTitle(name) : l.earlierAddTitle(name),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              Text(l.earlierText(name)),
              for (final b in bills)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(b.title),
                  subtitle: Text(
                    l.earlierBillLine(
                      formatMoney(b.amount, s.currency, l),
                      billSplitText(b, s, l),
                    ),
                  ),
                  value: selected.contains(b.id),
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      selected.add(b.id);
                    } else {
                      selected.remove(b.id);
                    }
                  }),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.earlierKeep),
          ),
          FilledButton(
            onPressed: selected.isEmpty
                ? null
                : () => Navigator.pop(context, true),
            child: Text(l.earlierInclude(selected.length)),
          ),
        ],
      ),
    ),
  );
  if (include == true) {
    await app.includeInEarlierBills(g, memberId, selected);
  } else if (include == false) {
    await app.markJoinPromptHandled(g, memberId);
  }
}
