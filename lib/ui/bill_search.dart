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
  final plainAmount = amount.replaceAll(',', '.');
  return words.every((w) {
    if (text.contains(w)) return true;
    final number = _plainNumber(w);
    return number != null && plainAmount.contains(number);
  });
}

/// A typed amount without thousands separators and with a point, so
/// "1.234,56" and "1,234.56" both become "1234.56" and "24,6" becomes
/// "24.6". Null when [word] is not a number.
String? _plainNumber(String word) {
  if (!RegExp(r'^\d[\d.,]*$').hasMatch(word)) return null;
  final last = word.lastIndexOf(RegExp('[.,]'));
  final decimals = last < 0 ? '' : word.substring(last + 1);
  if (last < 0 || decimals.length > 2) {
    return word.replaceAll(RegExp('[.,]'), '');
  }
  final whole = word.substring(0, last).replaceAll(RegExp('[.,]'), '');
  return '$whole.$decimals';
}
