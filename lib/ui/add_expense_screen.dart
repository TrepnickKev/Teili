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
  late final _category = TextEditingController(
    text: widget.existing == null
        ? null
        : _state.categoryOf(widget.existing!)?.name,
  );
  final _categoryFocus = FocusNode();

  /// Whether the category field was changed. Until then an edit keeps the
  /// bill's category, also when someone renames it meanwhile.
  bool _categoryTouched = false;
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
    _category.dispose();
    _categoryFocus.dispose();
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
    final category = e != null && !_categoryTouched
        ? e.categoryId
        : await widget.app.categoryFor(g, _category.text);
    if (e == null) {
      await widget.app.addExpense(
        g,
        title: _title.text,
        amount: amount,
        payer: _payer,
        participants: participants,
        percentages: percentages,
        date: _date,
        categoryId: category,
      );
    } else {
      await widget.app.editExpense(g, e.id, {
        'title': _title.text.trim(),
        'amount': amount,
        'payer': _payer,
        'participants': participants,
        'percentages': percentages,
        'date': _date.millisecondsSinceEpoch,
        'category': category,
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

  /// The optional category, typed with suggestions from the group's
  /// categories. A name that is not one of them yet is offered as new.
  Widget _categoryField(GroupState s, AppLocalizations l) =>
      RawAutocomplete<_CategoryPick>(
        textEditingController: _category,
        focusNode: _categoryFocus,
        displayStringForOption: (p) => p.name,
        optionsBuilder: (value) {
          final typed = categoryKey(value.text);
          final usage = s.categoryUsage;
          final known =
              s.categoriesInUse
                  .where((c) => categoryKey(c.name).contains(typed))
                  .toList()
                ..sort((a, b) {
                  final uses = usage[b.id]!.compareTo(usage[a.id]!);
                  return uses != 0
                      ? uses
                      : categoryKey(a.name).compareTo(categoryKey(b.name));
                });
          // A category without bills is not suggested, only found by its
          // full name.
          final exact = s.categoryNamed(value.text);
          return [
            for (final c in known) _CategoryPick(c.name, uses: usage[c.id]!),
            if (exact != null && !usage.containsKey(exact.id))
              _CategoryPick(exact.name),
            if (typed.isNotEmpty && exact == null)
              _CategoryPick(
                value.text.trim().replaceAll(RegExp(r'\s+'), ' '),
                isNew: true,
              ),
          ];
        },
        onSelected: (_) {
          _categoryFocus.unfocus();
          setState(() => _categoryTouched = true);
        },
        fieldViewBuilder: (context, controller, focus, onSubmitted) =>
            TextField(
              controller: controller,
              focusNode: focus,
              maxLength: maxCategoryLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l.expenseCategory,
                counterText: '',
                suffixIcon: controller.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: l.categoryClear,
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(() {
                          controller.clear();
                          _categoryTouched = true;
                        }),
                      ),
              ),
              onChanged: (_) => setState(() => _categoryTouched = true),
              onSubmitted: (_) => onSubmitted(),
            ),
        optionsViewBuilder: (context, onSelected, options) => Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240, maxWidth: 360),
              child: ListView(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                children: [
                  for (final p in options)
                    ListTile(
                      dense: true,
                      leading: Icon(p.isNew ? Icons.add : Icons.label_outline),
                      title: Text(p.isNew ? l.categoryAdd(p.name) : p.name),
                      subtitle: p.isNew ? null : Text(l.billCount(p.uses)),
                      onTap: () => onSelected(p),
                    ),
                ],
              ),
            ),
          ),
        ),
      );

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
          _categoryField(s, l),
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

/// A suggestion of the category field.
class _CategoryPick {
  const _CategoryPick(this.name, {this.uses = 0, this.isNew = false});
  final String name;
  final int uses;
  final bool isNew;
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
