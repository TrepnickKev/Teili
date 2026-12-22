import 'package:material_ui/material_ui.dart';

/// Teili's app icon, the two receipts on teal, at [size] logical pixels.
class TeiliLogo extends StatelessWidget {
  const TeiliLogo({super.key, required this.size});

  static const asset = 'assets/icon/teili_logo.png';

  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    asset,
    width: size,
    height: size,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
  );
}
