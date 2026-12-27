import 'package:material_ui/material_ui.dart';

import '../core/group_replica.dart';
import '../core/group_state.dart';
import '../core/receipt_parser.dart';
import '../core/split.dart';
import '../l10n/app_localizations.dart';
import '../state/app_controller.dart';
import 'activity_text.dart';
import 'avatar.dart';
import 'close_route.dart';
import 'format.dart';
import 'receipt_scan.dart';

/// Adds a bill, or edits [existing]. By default the bill is split equally
/// among all current members. It can also be split by percentage, by exact
/// amounts or by shares.
class AddExpenseScreen extends StatefulWidget {
  const AddExpenseScreen({
    super.key,
    required this.app,
    required this.groupId,
    this.existing,
    this.scan = scanReceipt,
  });

  final AppController app;
  final String groupId;
  final Expense? existing;

  /// Reads a receipt for "Scan receipt", replaced in tests.
  final Future<ReceiptGuess?> Function(BuildContext context) scan;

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
  SplitKind _kind = SplitKind.equal;
  final Map<String, TextEditingController> _percent = {};
  final Map<String, TextEditingController> _exact = {};
  final Map<String, TextEditingController> _share = {};

  GroupState get _state => widget.app.group(widget.groupId)!.state;

  /// Fills in the amount once, in the app's language (e.g. "12,50").
  bool _amountFilled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final e = widget.existing;
    if (_amountFilled || e == null) return;
    _amountFilled = true;
    final l = AppLocalizations.of(context)!;
    _amount.text = formatMoney(e.amount, '', l).trim();
    e.exactAmounts?.forEach(
      (id, v) => _exactFor(id).text = formatMoney(v, '', l).trim(),
    );
    _fillExact(l);
  }

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _payer = e?.payer ?? widget.app.me.publicKeyHex;
    _date = e == null ? DateTime.now() : safeTime(e.date);
    _participants =
        e?.participants.toSet() ??
        _state.activeMembers.map((m) => m.id).toSet();
    _kind = e?.splitKind ?? SplitKind.equal;
    _exactTouched = e?.exactAmounts != null;
    _resetPercentages();
    for (final id in _participants) {
      _shareFor(id).text = formatShare(oneShare);
    }
    e?.percentages?.forEach(
      (id, p) => _controllerFor(id).text = formatPercent(p),
    );
    e?.weights?.forEach((id, w) => _shareFor(id).text = formatShare(w));
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _category.dispose();
    _categoryFocus.dispose();
    for (final c in [..._percent.values, ..._exact.values, ..._share.values]) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerFor(String id) =>
      _percent.putIfAbsent(id, TextEditingController.new);
  TextEditingController _exactFor(String id) =>
      _exact.putIfAbsent(id, TextEditingController.new);
  TextEditingController _shareFor(String id) =>
      _share.putIfAbsent(id, TextEditingController.new);

  /// Gives every participant an equal percentage.
  void _resetPercentages() => equalShares(
    fullShare,
    _participants,
  ).forEach((id, p) => _controllerFor(id).text = formatPercent(p));

  /// Whether exact amounts were typed in by hand, or are the bill's own
  /// when editing it. Until then they follow the amount as an equal split.
  bool _exactTouched = false;

  /// Fills in an equal split of the amount as exact amounts, unless they
  /// were typed in by hand.
  void _fillExact(AppLocalizations l) {
    if (_exactTouched) return;
    final amount = parseMoney(_amount.text);
    final parts = amount == null || amount <= 0
        ? null
        : equalShares(amount, _participants);
    for (final id in _participants) {
      final v = parts?[id];
      _exactFor(id).text = v == null ? '' : formatMoney(v, '', l).trim();
    }
  }

  /// The entered exact amounts, or null if one is empty, invalid or zero.
  Map<String, int>? get _enteredExact {
    final out = <String, int>{};
    for (final id in _participants) {
      final v = parseMoney(_exactFor(id).text);
      if (v == null || v <= 0) return null;
      out[id] = v;
    }
    return out;
  }

  int get _exactTotal => _participants.fold(
    0,
    (sum, id) => sum + (parseMoney(_exactFor(id).text) ?? 0),
  );

  /// The entered shares, or null if one is empty, invalid or zero.
  Map<String, int>? get _enteredShares {
    final out = <String, int>{};
    for (final id in _participants) {
      final v = parseShare(_shareFor(id).text);
      if (v == null || v <= 0) return null;
      out[id] = v;
    }
    return out;
  }

  /// Whether the split as entered can be saved. A percentage split says
  /// what is wrong when saving instead, as it did before.
  bool get _splitComplete {
    switch (_kind) {
      case SplitKind.equal:
      case SplitKind.percentage:
        return true;
      case SplitKind.exact:
        final amount = parseMoney(_amount.text);
        return _enteredExact != null && amount != null && _exactTotal == amount;
      case SplitKind.shares:
        return _enteredShares != null;
    }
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
    if (_participants.isEmpty || !_splitComplete) return;
    Map<String, int>? percentages;
    final exact = _kind == SplitKind.exact ? _enteredExact : null;
    final weights = _kind == SplitKind.shares ? _enteredShares : null;
    if (_kind == SplitKind.percentage) {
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
      await _write(g, e, amount, participants, percentages, exact, weights);
    } catch (_) {
      if (mounted) setState(() => _saving = false);
      rethrow;
    }
    // Stays saving, so a tap until the screen is gone saves nothing twice.
    if (mounted) closeRoute(context);
  }

  Future<void> _write(
    GroupReplica g,
    Expense? e,
    int amount,
    List<String> participants,
    Map<String, int>? percentages,
    Map<String, int>? exact,
    Map<String, int>? weights,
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
        exactAmounts: exact,
        weights: weights,
        date: _date,
        categoryId: category,
      );
    } else {
      await widget.app.editExpense(g, e.id, {
        'title': _title.text.trim(),
        'amount': amount,
        'payer': _payer,
        'participants': participants,
        ...splitBody(
          percentages: percentages,
          exactAmounts: exact,
          weights: weights,
        ),
        'date': _keptDate(e),
        'category': category,
      });
    }
  }

  /// Fields filled in from a receipt, marked until the person changes them.
  final Set<String> _fromReceipt = {};

  Future<void> _scan() async {
    final l = AppLocalizations.of(context)!;
    final guess = await widget
        .scan(context)
        .then<ReceiptGuess?>(
          (g) => g,
          onError: (Object e) {
            if (e is! ReceiptScanError) throw e;
            if (mounted) {
              _tell(switch (e.problem) {
                ReceiptScanProblem.noCamera => l.receiptNoCamera,
                ReceiptScanProblem.pdfLocked => l.receiptPdfLocked,
                ReceiptScanProblem.pdfBroken => l.receiptPdfBroken,
                ReceiptScanProblem.noPicker => l.receiptNoPicker,
              });
            }
            return null;
          },
        );
    if (guess == null || !mounted) return;
    if (guess.isEmpty) {
      _tell(l.receiptNoTotal);
      return;
    }
    setState(() {
      _fromReceipt.clear();
      if (guess.amount != null) {
        _amount.text = formatMoney(guess.amount!, '', l).trim();
        _fromReceipt.add('amount');
        _fillExact(l);
      }
      // What was typed already stays.
      if (guess.title != null && _title.text.trim().isEmpty) {
        _title.text = guess.title!;
        _fromReceipt.add('title');
      }
      final d = guess.date;
      if (d != null) {
        _date = DateTime(d.year, d.month, d.day, _date.hour, _date.minute);
        _fromReceipt.add('date');
      }
    });
    _tell(guess.amount == null ? l.receiptNoTotal : l.receiptFilled);
  }

  /// How a field filled in from a receipt stands out, with [base] as it is
  /// otherwise.
  InputDecoration _marked(String field, InputDecoration base) {
    if (!_fromReceipt.contains(field)) return base;
    final c = Theme.of(context).colorScheme;
    return base.copyWith(
      filled: true,
      fillColor: c.tertiaryContainer,
      helperText: AppLocalizations.of(context)!.receiptCheck,
    );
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
    _fromReceipt.remove('date');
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
    switch (_kind) {
      case SplitKind.equal:
        return equalShares(amount, _participants);
      case SplitKind.percentage:
        final percentages = _enteredPercentages;
        if (percentages == null || _enteredTotal != fullShare) return null;
        return percentageShares(amount, percentages);
      case SplitKind.exact:
        return null;
      case SplitKind.shares:
        final weights = _enteredShares;
        return weights == null ? null : weightedShares(amount, weights);
    }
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
              s.categoriesOffered
                  .where((c) => categoryKey(c.name).contains(typed))
                  .toList()
                ..sort((a, b) {
                  final uses = (usage[b.id] ?? 0).compareTo(usage[a.id] ?? 0);
                  return uses != 0
                      ? uses
                      : categoryKey(a.name).compareTo(categoryKey(b.name));
                });
          // One whose bills are all gone is not suggested, only found by
          // its full name.
          final exact = s.categoryNamed(value.text);
          return [
            for (final c in known)
              _CategoryPick(c.name, uses: usage[c.id] ?? 0),
            if (exact != null && !known.any((c) => c.id == exact.id))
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

  /// The field for a participant's part, or null for an equal split.
  Widget? _partField(String id, String currency) {
    final (controller, suffix) = switch (_kind) {
      SplitKind.equal => (null, null),
      SplitKind.percentage => (_controllerFor(id), '%'),
      SplitKind.exact => (_exactFor(id), currency),
      SplitKind.shares => (_shareFor(id), null),
    };
    if (controller == null) return null;
    return SizedBox(
      width: _kind == SplitKind.exact ? 112 : 88,
      child: TextField(
        controller: controller,
        textAlign: TextAlign.end,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(suffixText: suffix),
        onChanged: (_) => setState(() {
          if (_kind == SplitKind.exact) _exactTouched = true;
        }),
      ),
    );
  }

  /// How much of the amount is still to split, or that it adds up.
  Widget _exactHint(GroupState s, AppLocalizations l, ThemeData theme) {
    final amount = parseMoney(_amount.text);
    final left = (amount ?? 0) - _exactTotal;
    final ok = _splitComplete;
    final text = amount == null || amount <= 0
        ? l.expenseEnterAmountFirst
        : _enteredExact == null
        ? l.expenseEnterAmounts
        : left == 0
        ? l.expenseExactDone
        : left > 0
        ? l.expenseExactLeft(formatMoney(left, s.currency, l))
        : l.expenseExactOver(formatMoney(-left, s.currency, l));
    return _hint(text, ok, theme);
  }

  /// How many shares there are in all.
  Widget _sharesHint(AppLocalizations l, ThemeData theme) {
    final weights = _enteredShares;
    return _hint(
      weights == null
          ? l.expenseEnterShares
          : l.expenseSharesTotal(
              formatShare(weights.values.fold(0, (a, w) => a + w)),
            ),
      weights != null,
      theme,
    );
  }

  Widget _hint(String text, bool ok, ThemeData theme) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(
      text,
      textAlign: TextAlign.end,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: ok ? null : theme.colorScheme.error,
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
          if (widget.existing == null)
            IconButton(
              tooltip: l.receiptScan,
              icon: const Icon(Icons.document_scanner_outlined),
              onPressed: _saving ? null : _scan,
            ),
          TextButton(
            onPressed: _saving || !_splitComplete ? null : _save,
            child: Text(l.commonSave),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _title,
            decoration: _marked(
              'title',
              InputDecoration(labelText: l.expenseDescription),
            ),
            onChanged: (_) {
              if (_fromReceipt.remove('title')) setState(() {});
            },
          ),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: _marked(
              'amount',
              InputDecoration(
                labelText: l.expenseAmount,
                suffixText: s.currency,
              ),
            ),
            onChanged: (_) => setState(() {
              _fromReceipt.remove('amount');
              _fillExact(l);
            }),
          ),
          _categoryField(s, l),
          ListTile(
            contentPadding: _fromReceipt.contains('date')
                ? const EdgeInsets.symmetric(horizontal: 12)
                : EdgeInsets.zero,
            tileColor: _fromReceipt.contains('date')
                ? theme.colorScheme.tertiaryContainer
                : null,
            leading: const Icon(Icons.event_outlined),
            title: Text(formatDay(_date, l)),
            subtitle: Text(
              _fromReceipt.contains('date') ? l.receiptCheck : l.expenseDate,
            ),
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
          DropdownButtonFormField<SplitKind>(
            initialValue: _kind,
            decoration: InputDecoration(labelText: l.expenseSplitHow),
            items: [
              DropdownMenuItem(
                value: SplitKind.equal,
                child: Text(l.expenseSplitEqually),
              ),
              DropdownMenuItem(
                value: SplitKind.exact,
                child: Text(l.expenseSplitUnequally),
              ),
              DropdownMenuItem(
                value: SplitKind.shares,
                child: Text(l.expenseByShares),
              ),
              DropdownMenuItem(
                value: SplitKind.percentage,
                child: Text(l.expenseByPercentage),
              ),
            ],
            onChanged: (v) => setState(() {
              _kind = v ?? _kind;
              _fillExact(l);
            }),
          ),
          const SizedBox(height: 8),
          for (final m in candidates)
            CheckboxListTile(
              controlAffinity: ListTileControlAffinity.leading,
              secondary: _participants.contains(m.id)
                  ? _partField(m.id, s.currency)
                  : null,
              // The avatar sits left of the name for every way to split,
              // with the part field, if any, on the right.
              title: Row(
                children: [
                  MemberAvatar(m.id, size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(m.name),
                        if (preview?[m.id] != null)
                          Text(
                            formatMoney(preview![m.id]!, s.currency, l),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              value: _participants.contains(m.id),
              onChanged: (v) => setState(() {
                if (v == true) {
                  _participants.add(m.id);
                  // Everyone else keeps what was typed in. A newcomer
                  // starts with one share and an empty amount.
                  _shareFor(m.id).text = formatShare(oneShare);
                  if (_exactTouched) _exactFor(m.id).text = '';
                } else if (_participants.length > 1) {
                  _participants.remove(m.id);
                }
                // Percentages have to add up to 100 %, so they start again.
                _resetPercentages();
                _fillExact(l);
              }),
            ),
          if (_kind == SplitKind.exact) _exactHint(s, l, theme),
          if (_kind == SplitKind.shares) _sharesHint(l, theme),
          if (_kind == SplitKind.percentage)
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
    final t = safeTime(ms);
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
