import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../state/app_controller.dart' show JoinStep;

/// Whether a join is running. Only one runs at a time, so a link tapped
/// twice does not join twice or stack two dialogs.
bool get joinRunning => _running;
bool _running = false;

/// Runs [body] unless a join is running already, and returns whether it ran.
Future<bool> runJoinAlone(Future<void> Function() body) async {
  if (_running) return false;
  _running = true;
  try {
    await body();
  } finally {
    _running = false;
  }
  return true;
}

/// Runs [join] while a dialog shows that Teili is joining [groupName] and
/// what it is doing. After [slowAfter] the dialog adds [slowText] and lets
/// the person carry on. Returns the join's result and whether the dialog was
/// still open at the end, so the caller only opens the group if the person
/// waited for it. The dialog only ever closes itself, also when other
/// screens opened on top of it meanwhile.
Future<(T, bool)> runWithJoinProgress<T>(
  BuildContext context,
  String groupName,
  Future<T> Function(void Function(JoinStep) onStep) join, {
  required String slowText,
  Duration slowAfter = const Duration(seconds: 12),
}) async {
  final step = ValueNotifier<JoinStep?>(null);
  final slow = ValueNotifier(false);
  final navigator = Navigator.of(context, rootNavigator: true);
  late final DialogRoute<void> route;
  void close() {
    if (route.isCurrent) {
      navigator.pop();
    } else if (route.isActive) {
      navigator.removeRoute(route);
    }
  }

  route = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => PopScope(
      canPop: false,
      child: _JoinProgressDialog(
        groupName: groupName,
        step: step,
        slow: slow,
        slowText: slowText,
        onBackground: close,
      ),
    ),
  );
  unawaited(navigator.push(route));
  final timer = Timer(slowAfter, () => slow.value = true);
  try {
    final result = await join((s) => step.value = s);
    return (result, route.isActive);
  } finally {
    timer.cancel();
    close();
  }
}

class _JoinProgressDialog extends StatelessWidget {
  const _JoinProgressDialog({
    required this.groupName,
    required this.step,
    required this.slow,
    required this.slowText,
    required this.onBackground,
  });

  final String groupName;
  final ValueNotifier<JoinStep?> step;
  final ValueNotifier<bool> slow;
  final String slowText;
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
                slowText,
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
