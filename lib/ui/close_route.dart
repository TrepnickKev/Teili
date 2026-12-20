import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Closes the screen or dialog [context] belongs to, with [result], and
/// nothing else. A plain pop after waiting for something would close
/// whatever opened on top meanwhile, such as a question about a newcomer,
/// and leave this screen open.
void closeRoute<T extends Object?>(BuildContext context, [T? result]) {
  final route = ModalRoute.of(context);
  if (route == null) return;
  _closeOnly(Navigator.of(context), route, result);
}

void _closeOnly<T extends Object?>(
  NavigatorState navigator,
  Route<T> route, [
  T? result,
]) {
  if (route.isCurrent) {
    navigator.pop(result);
  } else if (route.isActive) {
    navigator.removeRoute(route, result);
  }
}

/// Shows a dialog with a spinner and [label] that cannot be dismissed, and
/// returns what closes it again. Closing it closes only this dialog, also
/// when something opened on top of it meanwhile.
VoidCallback showWaitingDialog(BuildContext context, String label) {
  final navigator = Navigator.of(context, rootNavigator: true);
  final route = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 20),
            Expanded(child: Text(label)),
          ],
        ),
      ),
    ),
  );
  unawaited(navigator.push(route));
  return () => _closeOnly(navigator, route);
}
