import '../core/group_state.dart';
import '../l10n/app_localizations.dart';
import 'activity_text.dart';
import 'format.dart';

/// Whether bill or payment [e] matches the free-text [query] and, when
/// given, lies in category [categoryId]. Every word of the query must appear
/// in the description, the category, a name of the payer or a participant,
/// or the amount, which matches with a point or a comma.
bool billMatches(
  Expense e,
  GroupState s,
  AppLocalizations l,
  String query, {
  String? categoryId,
}) {
  if (categoryId != null && s.categoryOf(e)?.id != s.category(categoryId)?.id) {
    return false;
  }
  final words = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty);
  if (words.isEmpty) return true;
  final amount = formatMoney(e.amount, '', l).trim();
  final text = [
    expenseTitle(e, s, l),
    s.categoryOf(e)?.name ?? '',
    s.members[e.payer]?.name ?? '',
    for (final p in e.participants) s.members[p]?.name ?? '',
    amount.replaceAll(',', '.'),
    amount.replaceAll('.', ','),
  ].join('\n').toLowerCase();
  return words.every(text.contains);
}
