import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../state/app_controller.dart' show JoinStep;

/// Runs [join] while a dialog shows that Teili is joining [groupName] and
/// what it is doing. After [slowAfter] the dialog adds that the group is
/// added anyway and lets the person carry on. Returns the join's result and
/// whether the dialog was still open at the end, so the caller only opens
/// the group if the person waited for it.
Future<(T, bool)> runWithJoinProgress<T>(
  BuildContext context,
  String groupName,
  Future<T> Function(void Function(JoinStep) onStep) join, {
  Duration slowAfter = const Duration(seconds: 12),
}) async {
  final step = ValueNotifier<JoinStep?>(null);
  final slow = ValueNotifier(false);
  var open = true;
  final navigator = Navigator.of(context, rootNavigator: true);
  final dialog = showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => PopScope(
      canPop: false,
      child: _JoinProgressDialog(
        groupName: groupName,
        step: step,
        slow: slow,
        onBackground: () => Navigator.of(context).pop(),
      ),
    ),
  );
  unawaited(dialog.whenComplete(() => open = false));
  final timer = Timer(slowAfter, () => slow.value = true);
  try {
    final result = await join((s) => step.value = s);
    return (result, open);
  } finally {
    timer.cancel();
    if (open) navigator.pop();
    await dialog;
    step.dispose();
    slow.dispose();
  }
}

class _JoinProgressDialog extends StatelessWidget {
  const _JoinProgressDialog({
    required this.groupName,
    required this.step,
    required this.slow,
    required this.onBackground,
  });

  final String groupName;
  final ValueNotifier<JoinStep?> step;
  final ValueNotifier<bool> slow;
  final VoidCallback onBackground;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return ListenableBuilder(
      listenable: Listenable.merge([step, slow]),
      builder: (context, _) => AlertDialog(
        title: Text(l.joinProgressTitle(groupName)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            const SizedBox(
              width: 48,
              height: 48,
              child: CircularProgressIndicator(),
            ),
            const SizedBox(height: 24),
            Text(switch (step.value) {
              null => l.joinStepStart,
              JoinStep.nearby => l.joinStepNearby,
              JoinStep.relays => l.joinStepRelays,
            }, textAlign: TextAlign.center),
            if (slow.value) ...[
              const SizedBox(height: 16),
              Text(
                l.joinSlow,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
        actions: [
          if (slow.value)
            TextButton(
              onPressed: onBackground,
              child: Text(l.joinInBackground),
            ),
        ],
      ),
    );
  }
}
