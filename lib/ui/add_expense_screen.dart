import 'package:material_ui/material_ui.dart';

import '../core/group_replica.dart';
import '../core/group_state.dart';
import '../core/split.dart';
import '../l10n/app_localizations.dart';
import '../state/app_controller.dart';
import 'activity_text.dart';
import 'avatar.dart';
import 'format.dart';

/// Adds a bill, or edits [existing]. By default the bill is split equally
/// among all current members. It can also be split by percentage.
class AddExpenseScreen extends StatefulWidget {
  const AddExpenseScreen({
    super.key,
    required this.app,
    required this.groupId,
    this.existing,
  });

  final AppController app;
  final String groupId;
  final Expense? existing;

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _amount = TextEditingController();
  late String _payer;

  /// True while a save is under way, so a second tap does nothing.
  bool _saving = false;
  late DateTime _date;
  late Set<String> _participants;
  bool _byPercentage = false;
  final Map<String, TextEditingController> _percent = {};

  GroupState get _state => widget.app.group(widget.groupId)!.state;

  /// Fills in the amount once, in the app's language (e.g. "12,50").
  bool _amountFilled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final e = widget.existing;
    if (_amountFilled || e == null) return;
    _amountFilled = true;
    _amount.text = formatMoney(
      e.amount,
      '',
      AppLocalizations.of(context)!,
    ).trim();
  }

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _payer = e?.payer ?? widget.app.me.publicKeyHex;
    _date = e == null
        ? DateTime.now()
        : DateTime.fromMillisecondsSinceEpoch(e.date);
    _participants =
        e?.participants.toSet() ??
        _state.activeMembers.map((m) => m.id).toSet();
    final percentages = e?.percentages;
    if (percentages != null) {
      _byPercentage = true;
      percentages.forEach(
        (id, p) => _controllerFor(id).text = formatPercent(p),
      );
    } else {
      _resetPercentages();
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    for (final c in _percent.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerFor(String id) =>
      _percent.putIfAbsent(id, TextEditingController.new);

  /// Gives every participant an equal percentage.
  void _resetPercentages() {
    equalShares(
      fullShare,
      _participants,
    ).forEach((id, p) => _controllerFor(id).text = formatPercent(p));
  }

  /// The entered percentages, or null if one is empty, invalid or zero.
  Map<String, int>? get _enteredPercentages {
    final out = <String, int>{};
    for (final id in _participants) {
      final p = parsePercent(_controllerFor(id).text);
      if (p == null || p <= 0) return null;
      out[id] = p;
    }
    return out;
  }

  int get _enteredTotal => _participants.fold(
    0,
    (sum, id) => sum + (parsePercent(_controllerFor(id).text) ?? 0),
  );

  Future<void> _save() async {
    if (_saving) return;
    final l = AppLocalizations.of(context)!;
    final amount = parseMoney(_amount.text);
    if (_title.text.trim().isEmpty || amount == null || amount <= 0) {
      _tell(l.expenseEnterDescriptionAmount);
      return;
    }
    if (_participants.isEmpty) return;
    Map<String, int>? percentages;
    if (_byPercentage) {
      percentages = _enteredPercentages;
      if (percentages == null) {
        _tell(l.expenseEnterPercentages);
        return;
      }
      final total = _enteredTotal;
      if (total != fullShare) {
        _tell(l.expensePercentagesWrong(formatPercent(total)));
        return;
      }
    }
    final g = widget.app.group(widget.groupId);
    if (g == null) return;
    final participants = _participants.toList()..sort();
    final e = widget.existing;
    setState(() => _saving = true);
    try {
      await _write(g, e, amount, participants, percentages);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _write(
    GroupReplica g,
    Expense? e,
    int amount,
    List<String> participants,
    Map<String, int>? percentages,
  ) async {
    if (e == null) {
      await widget.app.addExpense(
        g,
        title: _title.text,
        amount: amount,
        payer: _payer,
        participants: participants,
        percentages: percentages,
        date: _date,
      );
    } else {
      await widget.app.editExpense(g, e.id, {
        'title': _title.text.trim(),
        'amount': amount,
        'payer': _payer,
        'participants': participants,
        'percentages': percentages,
        'date': _date.millisecondsSinceEpoch,
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null) return;
    // Keep the time of day so bills on the same day stay in order.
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

  /// What each participant pays with the current input, if it is complete.
  Map<String, int>? get _preview {
    final amount = parseMoney(_amount.text);
    if (amount == null || amount <= 0 || _participants.isEmpty) return null;
    if (!_byPercentage) return equalShares(amount, _participants);
    final percentages = _enteredPercentages;
    if (percentages == null || _enteredTotal != fullShare) return null;
    return percentageShares(amount, percentages);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final s = _state;
    final theme = Theme.of(context);
    final candidates = s.members.values
        .where((m) => !m.left || _participants.contains(m.id) || m.id == _payer)
        .toList();
    final preview = _preview;
    final total = _enteredTotal;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existing == null ? l.expenseAddTitle : l.expenseEditTitle,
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
          TextField(
            controller: _title,
            decoration: InputDecoration(labelText: l.expenseDescription),
          ),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: l.expenseAmount,
              suffixText: s.currency,
            ),
            onChanged: (_) => setState(() {}),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_outlined),
            title: Text(formatDay(_date, l)),
            subtitle: Text(l.expenseDate),
            onTap: _pickDate,
          ),
          DropdownButtonFormField<String>(
            initialValue: _payer,
            decoration: InputDecoration(labelText: l.expensePaidBy),
            items: [
              for (final m in candidates)
                DropdownMenuItem(value: m.id, child: Text(m.name)),
            ],
            onChanged: (v) => setState(() => _payer = v ?? _payer),
          ),
          const SizedBox(height: 16),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: false, label: Text(l.expenseSplitEqually)),
              ButtonSegment(value: true, label: Text(l.expenseByPercentage)),
            ],
            selected: {_byPercentage},
            onSelectionChanged: (v) => setState(() => _byPercentage = v.first),
          ),
          const SizedBox(height: 8),
          for (final m in candidates)
            CheckboxListTile(
              controlAffinity: ListTileControlAffinity.leading,
              secondary: _byPercentage && _participants.contains(m.id)
                  ? SizedBox(
                      width: 88,
                      child: TextField(
                        controller: _controllerFor(m.id),
                        textAlign: TextAlign.end,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(suffixText: '%'),
                        onChanged: (_) => setState(() {}),
                      ),
                    )
                  : MemberAvatar(m.id, size: 32),
              title: Text(m.name),
              subtitle: preview?[m.id] == null
                  ? null
                  : Text(formatMoney(preview![m.id]!, s.currency, l)),
              value: _participants.contains(m.id),
              onChanged: (v) => setState(() {
                if (v == true) {
                  _participants.add(m.id);
                } else if (_participants.length > 1) {
                  _participants.remove(m.id);
                }
                // A different set of people starts again from equal parts.
                _resetPercentages();
              }),
            ),
          if (_byPercentage)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l.expensePercentTotal(formatPercent(total)),
                textAlign: TextAlign.end,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: total == fullShare ? null : theme.colorScheme.error,
                ),
              ),
            ),
          if (widget.existing != null)
            ...billHistory(context, s, widget.existing!.id, l),
        ],
      ),
    );
  }
}

/// Who added and changed bill [id], and when, newest first.
List<Widget> billHistory(
  BuildContext context,
  GroupState s,
  String id,
  AppLocalizations l,
) {
  final entries = s.historyOf(id).reversed.toList();
  if (entries.isEmpty) return const [];
  String when(int ms) {
    final t = DateTime.fromMillisecondsSinceEpoch(ms);
    return l.dateWithTime(formatDay(t, l), formatTime(t));
  }

  return [
    const SizedBox(height: 24),
    Text(l.expenseHistory, style: Theme.of(context).textTheme.titleSmall),
    for (final a in entries)
      ListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        leading: MemberAvatar(a.author, size: 28),
        title: Text(describeActivity(a, s, l)),
        subtitle: Text(when(a.timestamp)),
      ),
  ];
}
