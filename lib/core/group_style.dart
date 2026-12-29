/// The kinds of group of version 0.6.0, each with an icon and a default
/// colour. Still read, so that their groups keep both, but no longer
/// written. Groups now have an icon and a colour of their own.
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
  handyman(GroupColor.orange),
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
  purple(0xFFC9C3EE, 0xFF4C4777),
  mint(0xFFB3E6CC, 0xFF30644C),
  sky(0xFFACD9EC, 0xFF2E5A70),
  slate(0xFFBFC9D4, 0xFF475362),
  plum(0xFFDBBEE0, 0xFF66426C),
  sand(0xFFDFD0B9, 0xFF62523C),
  lime(0xFFE2EBA2, 0xFF596020);

  const GroupColor(this.light, this.dark);

  /// ARGB in the light theme.
  final int light;

  /// ARGB in the dark theme.
  final int dark;

  /// The colour of that name, or null for none or an unknown one.
  static GroupColor? named(Object? name) =>
      values.where((c) => c.name == name).firstOrNull;

  /// The colours that came first. A group of the kind Other takes its
  /// colour from these only, so it keeps it and looks the same on versions
  /// that do not know the newer ones.
  static const fromIdColors = [
    blue,
    teal,
    green,
    amber,
    orange,
    red,
    pink,
    purple,
  ];

  /// All colours in the order of the picker, round the colour wheel so that
  /// similar ones sit together, with the greyish Slate and Sand at the end.
  static const pickerOrder = [
    red,
    orange,
    amber,
    lime,
    green,
    mint,
    teal,
    sky,
    blue,
    purple,
    plum,
    pink,
    slate,
    sand,
  ];

  /// A colour picked from a group id, the same on every phone.
  static GroupColor fromId(String groupId) {
    var h = 0;
    for (final c in groupId.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return fromIdColors[h % fromIdColors.length];
  }
}
