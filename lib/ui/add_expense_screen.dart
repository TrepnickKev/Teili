import 'package:material_ui/material_ui.dart';

import '../core/group_state.dart';
import '../core/split.dart';
import '../state/app_controller.dart';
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
  late final _amount = TextEditingController(
    text: widget.existing == null
        ? ''
        : formatMoney(widget.existing!.amount, '').trim(),
  );
  late String _payer;
  late Set<String> _participants;
  bool _byPercentage = false;
  final Map<String, TextEditingController> _percent = {};

  GroupState get _state => widget.app.group(widget.groupId)!.state;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _payer = e?.payer ?? widget.app.me.publicKeyHex;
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
    final amount = parseMoney(_amount.text);
    if (_title.text.trim().isEmpty || amount == null || amount <= 0) {
      _tell('Enter a description and an amount');
      return;
    }
    if (_participants.isEmpty) return;
    Map<String, int>? percentages;
    if (_byPercentage) {
      percentages = _enteredPercentages;
      if (percentages == null) {
        _tell('Enter a percentage above 0 for everyone in the bill');
        return;
      }
      final total = _enteredTotal;
      if (total != fullShare) {
        _tell(
          'The percentages add up to ${formatPercent(total)} %. '
          'They need to add up to 100 %.',
        );
        return;
      }
    }
    final g = widget.app.group(widget.groupId)!;
    final participants = _participants.toList()..sort();
    final e = widget.existing;
    if (e == null) {
      await widget.app.addExpense(
        g,
        title: _title.text,
        amount: amount,
        payer: _payer,
        participants: participants,
        percentages: percentages,
        date: DateTime.now(),
      );
    } else {
      await widget.app.editExpense(g, e.id, {
        'title': _title.text.trim(),
        'amount': amount,
        'payer': _payer,
        'participants': participants,
        'percentages': percentages,
      });
    }
    if (mounted) Navigator.pop(context);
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
    final s = _state;
    final theme = Theme.of(context);
    final candidates = s.members.values
        .where((m) => !m.left || _participants.contains(m.id))
        .toList();
    final preview = _preview;
    final total = _enteredTotal;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Add bill' : 'Edit bill'),
        actions: [TextButton(onPressed: _save, child: const Text('Save'))],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Description'),
          ),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Amount',
              suffixText: s.currency,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _payer,
            decoration: const InputDecoration(labelText: 'Paid by'),
            items: [
              for (final m in candidates)
                DropdownMenuItem(value: m.id, child: Text(m.name)),
            ],
            onChanged: (v) => setState(() => _payer = v ?? _payer),
          ),
          const SizedBox(height: 16),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Split equally')),
              ButtonSegment(value: true, label: Text('By percentage')),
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
                  : Text(formatMoney(preview![m.id]!, s.currency)),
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
                'Total ${formatPercent(total)} % of 100 %',
                textAlign: TextAlign.end,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: total == fullShare ? null : theme.colorScheme.error,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
