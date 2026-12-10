import 'package:material_ui/material_ui.dart';

import '../core/group_state.dart';
import '../state/app_controller.dart';
import 'avatar.dart';
import 'format.dart';

/// Adds a bill, or edits [existing]. By default the bill is split equally
/// among all current members.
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

  GroupState get _state => widget.app.group(widget.groupId)!.state;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _payer = e?.payer ?? widget.app.me.publicKeyHex;
    _participants =
        e?.participants.toSet() ??
        _state.activeMembers.map((m) => m.id).toSet();
  }

  Future<void> _save() async {
    final amount = parseMoney(_amount.text);
    if (_title.text.trim().isEmpty || amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a description and an amount')),
      );
      return;
    }
    if (_participants.isEmpty) return;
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
        date: DateTime.now(),
      );
    } else {
      await widget.app.editExpense(g, e.id, {
        'title': _title.text.trim(),
        'amount': amount,
        'payer': _payer,
        'participants': participants,
      });
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = _state;
    final candidates = s.members.values
        .where((m) => !m.left || _participants.contains(m.id))
        .toList();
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
          Text(
            'Split equally between',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          for (final m in candidates)
            CheckboxListTile(
              secondary: MemberAvatar(m.id, size: 32),
              title: Text(m.name),
              value: _participants.contains(m.id),
              onChanged: (v) => setState(() {
                if (v == true) {
                  _participants.add(m.id);
                } else if (_participants.length > 1) {
                  _participants.remove(m.id);
                }
              }),
            ),
        ],
      ),
    );
  }
}
