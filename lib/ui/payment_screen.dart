import 'package:material_ui/material_ui.dart';

import '../core/group_state.dart';
import '../core/split.dart';
import '../l10n/app_localizations.dart';
import '../state/app_controller.dart';
import 'activity_text.dart' show expenseTitle;
import 'add_expense_screen.dart' show billHistory;
import 'close_route.dart';
import 'format.dart';

/// Records a payment between two members (cash, bank transfer, …), or
/// edits [existing]. Stored like a bill from [from] for [to] only, marked
/// as a settlement, so balances move by the amount.
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({
    super.key,
    required this.app,
    required this.groupId,
    this.transfer,
    this.existing,
  });

  final AppController app;
  final String groupId;

  /// Prefills payer, recipient and the open amount.
  final Transfer? transfer;
  final Expense? existing;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final _title = TextEditingController();
  final _amount = TextEditingController();
  late String _from;
  late String _to;
  late DateTime _date;
  bool _saving = false;
  bool _filled = false;

  /// What the description field started with, to tell whether it was
  /// changed.
  String _shownTitle = '';

  GroupState get _state => widget.app.group(widget.groupId)!.state;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final t = widget.transfer;
    final me = widget.app.me.publicKeyHex;
    _from = e?.payer ?? t?.from ?? me;
    _to =
        e?.participants.single ??
        t?.to ??
        _state.activeMembers
            .map((m) => m.id)
            .firstWhere((id) => id != _from, orElse: () => _from);
    _date = e == null ? DateTime.now() : safeTime(e.date);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_filled) return;
    _filled = true;
    final l = AppLocalizations.of(context)!;
    final e = widget.existing;
    final amount = e?.amount ?? widget.transfer?.amount;
    if (amount != null) _amount.text = formatMoney(amount, '', l).trim();
    _shownTitle = e == null ? _suggested(l) : expenseTitle(e, _state, l);
    _title.text = _shownTitle;
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  String _suggested(AppLocalizations l) => l.billSettlement(
    _state.members[_from]?.name ?? '?',
    _state.members[_to]?.name ?? '?',
  );

  /// Changing who pays whom also changes a suggested description.
  void _setPair(String from, String to) {
    final l = AppLocalizations.of(context)!;
    final followed = _title.text.trim() == _suggested(l);
    setState(() {
      _from = from;
      _to = to;
      if (followed) _title.text = _suggested(l);
    });
  }

  /// '' for a description left as suggested, the existing title when it
  /// was not touched, otherwise what was typed.
  String _storedTitle(AppLocalizations l) {
    final text = _title.text.trim();
    final e = widget.existing;
    // An untouched stored title stays, whoever paid: the Lightning one
    // keeps its icon, a typed one stays as typed.
    if (e != null && text == _shownTitle && e.title.isNotEmpty) return e.title;
    if (text.isEmpty || text == _suggested(l)) return '';
    return text;
  }

  Future<void> _save() async {
    if (_saving) return;
    final l = AppLocalizations.of(context)!;
    final amount = parseMoney(_amount.text);
    if (amount == null || amount <= 0) {
      _tell(l.paymentEnterAmount);
      return;
    }
    if (_from == _to) {
      _tell(l.paymentSameMember);
      return;
    }
    final g = widget.app.group(widget.groupId);
    if (g == null) return;
    setState(() => _saving = true);
    try {
      final e = widget.existing;
      if (e == null) {
        await widget.app.addExpense(
          g,
          title: _storedTitle(l),
          amount: amount,
          payer: _from,
          participants: [_to],
          date: _date,
          settlement: true,
        );
      } else {
        await widget.app.editExpense(g, e.id, {
          'title': _storedTitle(l),
          'amount': amount,
          'payer': _from,
          'participants': [_to],
          'date': _keptDate(e),
        });
      }
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      rethrow;
    }
    // Stays saving, so a tap until the screen is gone saves nothing twice.
    if (mounted) closeRoute(context);
  }

  /// The stored date when it was not changed, so a date that shows as the
  /// nearest one DateTime can hold is saved as it was.
  int _keptDate(Expense e) =>
      _date == safeTime(e.date) ? e.date : _date.millisecondsSinceEpoch;

  Future<void> _pickDate() async {
    final first = DateTime(2000);
    final last = DateTime.now().add(const Duration(days: 365));
    final picked = await showDatePicker(
      context: context,
      // A date from another phone may lie outside what can be picked,
      // the picker then opens at the nearest day it offers.
      initialDate: _date.isBefore(first)
          ? first
          : _date.isAfter(last)
          ? last
          : _date,
      firstDate: first,
      lastDate: last,
    );
    if (picked == null) return;
    setState(
      () => _date = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _date.hour,
        _date.minute,
      ),
    );
  }

  void _tell(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final s = _state;
    final people = s.members.values
        .where((m) => !m.left || m.id == _from || m.id == _to)
        .toList();
    final open = widget.transfer?.amount;
    final entered = parseMoney(_amount.text);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existing == null ? l.paymentTitle : l.paymentEditTitle,
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(l.commonSave),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String>(
            initialValue: _from,
            decoration: InputDecoration(labelText: l.paymentFrom),
            items: [
              for (final m in people)
                DropdownMenuItem(value: m.id, child: Text(m.name)),
            ],
            onChanged: (v) => _setPair(v ?? _from, _to),
          ),
          DropdownButtonFormField<String>(
            initialValue: _to,
            decoration: InputDecoration(labelText: l.paymentTo),
            items: [
              for (final m in people)
                DropdownMenuItem(value: m.id, child: Text(m.name)),
            ],
            onChanged: (v) => _setPair(_from, v ?? _to),
          ),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: l.expenseAmount,
              suffixText: s.currency,
              helperText:
                  open != null &&
                      entered != null &&
                      entered > 0 &&
                      entered < open
                  ? l.paymentRestOpen(
                      formatMoney(open - entered, s.currency, l),
                    )
                  : null,
            ),
            onChanged: (_) => setState(() {}),
          ),
          TextField(
            controller: _title,
            decoration: InputDecoration(labelText: l.expenseDescription),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_outlined),
            title: Text(formatDay(_date, l)),
            subtitle: Text(l.paymentDate),
            onTap: _pickDate,
          ),
          if (widget.existing != null)
            ...billHistory(context, s, widget.existing!.id, l),
        ],
      ),
    );
  }
}
