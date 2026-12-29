/// Kinds of group, each with an icon and a default colour in the app.
enum GroupType {
  travel(GroupColor.blue),
  trip(GroupColor.teal),
  home(GroupColor.green),
  couple(GroupColor.pink),
  family(GroupColor.orange),
  friends(GroupColor.purple),
  party(GroupColor.amber),
  food(GroupColor.red),
  sports(GroupColor.teal),
  gaming(GroupColor.purple),
  crafts(GroupColor.amber),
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

/// The colours a group can have: soft tints, pastel in the light theme and
/// deep and muted in the dark theme. Only the name is synced, so every
/// phone shows the tint that fits its own theme.
///
/// The tints are adapted from Caravella's group palette
/// (https://github.com/calca/caravella, MIT License, Copyright (c) 2025
/// Gianluigi Calcaterra).
enum GroupColor {
  blue(0xFFAFC3F0, 0xFF34497A),
  teal(0xFFA9D8D0, 0xFF2F5F59),
  green(0xFFC3DDB0, 0xFF45603A),
  amber(0xFFF0DF96, 0xFF6A5D1E),
  orange(0xFFF7CB9B, 0xFF765020),
  red(0xFFF4B6A6, 0xFF7A4035),
  pink(0xFFEDB6C4, 0xFF74404E),
  purple(0xFFC9C3EE, 0xFF4C4777);

  const GroupColor(this.light, this.dark);

  /// ARGB in the light theme.
  final int light;

  /// ARGB in the dark theme.
  final int dark;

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
