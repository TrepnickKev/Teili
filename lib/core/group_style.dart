/// Kinds of group, each with an icon and a default colour in the app.
enum GroupType {
  travel(GroupColor.blue),
  home(GroupColor.green),
  couple(GroupColor.pink),
  family(GroupColor.orange),
  friends(GroupColor.purple),
  party(GroupColor.amber),
  food(GroupColor.red),
  sports(GroupColor.teal),
  work(GroupColor.blue),
  other(null);

  const GroupType(this.defaultColor);

  /// Null for [other], whose colour comes from the group's id.
  final GroupColor? defaultColor;

  /// The type of that name, or [other] for anything unknown, such as a type
  /// a newer version added.
  static GroupType named(Object? name) =>
      values.where((t) => t.name == name).firstOrNull ?? other;
}

/// The colours a group can have. Each is a seed the app turns into tones
/// that read well in light and dark mode.
enum GroupColor {
  blue(0xFF3F6FD8),
  teal(0xFF00897B),
  green(0xFF43A047),
  amber(0xFFF9A825),
  orange(0xFFF4511E),
  red(0xFFE53935),
  pink(0xFFD81B60),
  purple(0xFF7E57C2);

  const GroupColor(this.seed);

  /// ARGB.
  final int seed;

  /// The colour of that name, or null for none or an unknown one.
  static GroupColor? named(Object? name) =>
      values.where((c) => c.name == name).firstOrNull;

  /// A colour picked from a group id, the same on every phone.
  static GroupColor fromId(String groupId) {
    var h = 0;
    for (final c in groupId.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return values[h % values.length];
  }
}
