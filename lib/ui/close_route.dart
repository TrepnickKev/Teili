import 'package:material_ui/material_ui.dart';

/// Closes the screen or dialog [context] belongs to, with [result], and
/// nothing else. A plain pop after waiting for something would close
/// whatever opened on top meanwhile, such as a question about a newcomer,
/// and leave this screen open.
void closeRoute<T extends Object?>(BuildContext context, [T? result]) {
  final route = ModalRoute.of(context);
  if (route == null) return;
  final navigator = Navigator.of(context);
  if (route.isCurrent) {
    navigator.pop(result);
  } else if (route.isActive) {
    navigator.removeRoute(route, result);
  }
}
