import 'package:animal_avatar/animal_avatar.dart';
import 'package:material_ui/material_ui.dart';

import '../core/group_state.dart';

/// A member's avatar, drawn by the same generator EmberSpark uses and seeded
/// with the member's public key, so it is unique and identical on every phone.
/// The Bitcoin badge is off because this app has no payments.
class MemberAvatar extends StatelessWidget {
  const MemberAvatar(this.memberId, {this.size = 40, super.key});

  /// The avatar of [id] in a group: a member who took over a managed member
  /// may have kept that member's avatar.
  MemberAvatar.of(GroupState s, String id, {this.size = 40, super.key})
    : memberId = s.member(id)?.avatarSeed ?? id;

  final String memberId;
  final double size;

  @override
  Widget build(BuildContext context) =>
      AnimalAvatar(memberId, size: size, showBadge: false);
}
