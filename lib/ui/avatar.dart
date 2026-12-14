import 'package:animal_avatar/animal_avatar.dart';
import 'package:material_ui/material_ui.dart';

/// A member's avatar, drawn by the same generator EmberSpark uses and seeded
/// with the member's public key, so it is unique and identical on every phone.
/// The Bitcoin badge is off because this app has no payments.
class MemberAvatar extends StatelessWidget {
  const MemberAvatar(this.memberId, {this.size = 40, super.key});

  final String memberId;
  final double size;

  @override
  Widget build(BuildContext context) =>
      AnimalAvatar(memberId, size: size, showBadge: false);
}
