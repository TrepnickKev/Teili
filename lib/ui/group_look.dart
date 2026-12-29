import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/group_picture.dart' show maxPictureBytes;
import '../core/group_replica.dart';
import '../core/group_state.dart';
import '../l10n/app_localizations.dart';
import 'group_icon_data.dart';
import '../state/app_controller.dart';

/// Makes a picture small enough to share, see PictureShrink.kt.
const _picture = MethodChannel('teili/picture');

/// Whether this phone can choose a group picture, which needs
/// PictureShrink. Replaceable in tests.
bool canSharePictures = Platform.isAndroid;

/// The Material icon of a group icon id, the neutral one for an id this
/// version doesn't know.
IconData groupIconGlyph(String id) =>
    groupIconData[id] ?? groupIconData[neutralGroupIcon]!;

/// The name of a group icon in the app's language.
String groupIconLabel(String id, BuildContext context) =>
    (groupIconNamed(id) ?? groupIconNamed(neutralGroupIcon)!).label(
      Localizations.localeOf(context).languageCode,
    );

String iconSectionName(IconSection s, AppLocalizations l) => switch (s) {
  IconSection.travel => l.iconSectionTravel,
  IconSection.home => l.iconSectionHome,
  IconSection.food => l.iconSectionFood,
  IconSection.sports => l.iconSectionSports,
  IconSection.hobbies => l.iconSectionHobbies,
  IconSection.nature => l.iconSectionNature,
  IconSection.vehicles => l.iconSectionVehicles,
  IconSection.events => l.iconSectionEvents,
  IconSection.work => l.iconSectionWork,
  IconSection.health => l.iconSectionHealth,
  IconSection.music => l.iconSectionMusic,
  IconSection.more => l.iconSectionMore,
};

String groupColorName(GroupColor c, AppLocalizations l) => switch (c) {
  GroupColor.blue => l.groupColorBlue,
  GroupColor.teal => l.groupColorTeal,
  GroupColor.green => l.groupColorGreen,
  GroupColor.amber => l.groupColorAmber,
  GroupColor.orange => l.groupColorOrange,
  GroupColor.red => l.groupColorRed,
  GroupColor.pink => l.groupColorPink,
  GroupColor.purple => l.groupColorPurple,
  GroupColor.mint => l.groupColorMint,
  GroupColor.sky => l.groupColorSky,
  GroupColor.slate => l.groupColorSlate,
  GroupColor.plum => l.groupColorPlum,
  GroupColor.sand => l.groupColorSand,
  GroupColor.lime => l.groupColorLime,
};

/// How a group's colour is painted in one theme. The way the text colour is
/// found follows Caravella's GroupLook (MIT, see [GroupColor]).
class GroupTint {
  const GroupTint._(this.tint, this.onTint, this.faded, this.brightness);

  final Brightness brightness;

  /// The soft tint itself, where the colour is strongest.
  final Color tint;

  /// Text and icons on [tint] and [faded]: a deep or a very light shade of
  /// the same hue, at least 4.5 to 1 on both.
  final Color onTint;

  /// Where the colour fades out, most of the way to [surface].
  final Color faded;

  /// The large icon in the background, the text colour made faint. A
  /// little fainter in the dark theme, so text over it stays readable.
  Color get mark =>
      onTint.withValues(alpha: brightness == Brightness.dark ? 0.10 : 0.14);

  /// A tile on the tint, such as the figures in the group header. A dark
  /// wash in the dark theme, where a light one would wash out the light
  /// text.
  Color get tile => brightness == Brightness.dark
      ? const Color(0x33000000)
      : onTint.withValues(alpha: 0.14);

  /// The frame of what you owe, a soft terracotta wash, light on the light
  /// theme and deep on the dark one, so the text on it reads better still.
  Color get oweTile => brightness == Brightness.dark
      ? const Color(0x8C4A1808)
      : const Color(0x73FFC4AE);

  /// What you owe, a soft terracotta rather than an alarm red, readable on
  /// [oweTile] over every tint.
  Color get owe => brightness == Brightness.dark
      ? const Color(0xFFFFD9C7)
      : const Color(0xFF521C08);

  /// The tick of a settled group, a calm green, visible on every tint.
  Color get settled => brightness == Brightness.dark
      ? const Color(0xFFA5DCA0)
      : const Color(0xFF13521C);

  /// From [tint] at the start to [faded] at the end.
  LinearGradient fade({
    AlignmentGeometry begin = AlignmentDirectional.topStart,
    AlignmentGeometry end = AlignmentDirectional.bottomEnd,
  }) => LinearGradient(begin: begin, end: end, colors: [tint, faded]);

  static final _cache = <(GroupColor, Brightness, Color), GroupTint>{};

  static GroupTint of(GroupColor c, Brightness brightness, Color surface) =>
      _cache[(c, brightness, surface)] ??= _make(c, brightness, surface);

  static GroupTint _make(GroupColor c, Brightness brightness, Color surface) {
    final dark = brightness == Brightness.dark;
    final tint = Color(dark ? c.dark : c.light);
    final hsl = HSLColor.fromColor(tint);
    final onTint = hsl
        .withSaturation(hsl.saturation.clamp(0.0, 0.5))
        .withLightness(dark ? 0.95 : 0.15)
        .toColor();
    return GroupTint._(
      tint,
      onTint,
      Color.lerp(tint, surface, 0.6)!,
      brightness,
    );
  }

  /// Text and badges on a group's picture under [pictureShade]: white,
  /// with the tones of the dark theme, in either theme.
  static GroupTint onPicture(GroupColor c) {
    final dark = of(c, Brightness.dark, const Color(0xFF000000));
    return GroupTint._(
      dark.tint,
      const Color(0xFFFFFFFF),
      dark.faded,
      Brightness.dark,
    );
  }

  /// The shade over a picture on a group card, from where the text starts
  /// to the end, dark enough for white text on a white picture.
  static const pictureShade = [Color(0xCC000000), Color(0xA6000000)];

  /// The tint of [c] in the theme of [context].
  static GroupTint ofContext(BuildContext context, GroupColor c) {
    final theme = Theme.of(context);
    return of(c, theme.brightness, theme.colorScheme.surface);
  }
}

/// The icon of a group, large and fading out towards the bottom, in the
/// background of its card and header. Decorative only, so screen readers
/// skip it.
class GroupMark extends StatelessWidget {
  const GroupMark({
    super.key,
    required this.icon,
    required this.size,
    required this.color,
  });

  /// A group icon id.
  final String icon;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0x00FFFFFF)],
          stops: [0.35, 1],
        ).createShader(rect),
        child: Icon(groupIconGlyph(icon), size: size, color: color),
      ),
    ),
  );
}

/// A group's round badge: its picture, or its icon on its colour.
class GroupAvatar extends StatelessWidget {
  const GroupAvatar({
    super.key,
    required this.state,
    this.picture,
    this.size = 48,
  });

  final GroupState state;
  final Uint8List? picture;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tint = GroupTint.ofContext(context, state.color);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: picture == null ? tint.fade() : null,
          borderRadius: BorderRadius.circular(size * 0.3),
          image: picture == null
              ? null
              : DecorationImage(
                  image: ResizeImage(
                    MemoryImage(picture!),
                    width: (size * dpr * 2).round(),
                  ),
                  fit: BoxFit.cover,
                ),
        ),
        child: picture == null
            ? Icon(
                groupIconGlyph(state.icon),
                size: size * 0.55,
                color: tint.onTint,
              )
            : null,
      ),
    );
  }
}

/// Picks the icon and the colour of a group, each on its own. Null is the
/// automatic one, the icon that fits [name] and the colour from [groupId].
class GroupLookPicker extends StatelessWidget {
  const GroupLookPicker({
    super.key,
    required this.groupId,
    required this.name,
    required this.icon,
    required this.color,
    required this.onChanged,
  });

  /// Empty for a group not made yet, which has no automatic colour yet.
  final String groupId;
  final String name;
  final String? icon;
  final GroupColor? color;
  final void Function(String? icon, GroupColor? color) onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    // A group not made yet has no id, so its automatic swatch shows no
    // colour rather than a wrong one.
    final autoColor = groupId.isEmpty ? null : GroupColor.fromId(groupId);
    final shownColor = color ?? autoColor;
    final shownIcon = icon ?? automaticIcon(name);
    final tint = shownColor == null
        ? null
        : GroupTint.ofContext(context, shownColor);

    Widget swatch(GroupColor? c) {
      final shown = c ?? autoColor;
      final selected = c == color;
      final t = shown == null ? null : GroupTint.ofContext(context, shown);
      final fill = t?.tint ?? theme.colorScheme.surfaceContainerHighest;
      final on = t?.onTint ?? theme.colorScheme.onSurfaceVariant;
      final label = c == null ? l.groupLookColorAuto : groupColorName(c, l);
      return Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        child: Tooltip(
          message: label,
          child: InkResponse(
            onTap: () => onChanged(icon, c),
            radius: 24,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: fill,
                shape: BoxShape.circle,
                // Soft tints need an edge on the page.
                border: Border.all(
                  color: selected
                      ? theme.colorScheme.onSurface
                      : theme.colorScheme.outlineVariant,
                  width: selected ? 3 : 1,
                ),
              ),
              child: c == null
                  ? Icon(Icons.auto_awesome, size: 18, color: on)
                  : selected
                  ? Icon(Icons.check, size: 20, color: on)
                  : null,
            ),
          ),
        ),
      );
    }

    final iconName = groupIconLabel(shownIcon, context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l.groupLookIcon, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Semantics(
          button: true,
          label: l.groupIconChoose,
          value: icon == null ? '${l.groupIconAutomatic}, $iconName' : iconName,
          excludeSemantics: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              final picked = await Navigator.of(context).push<IconChoice>(
                MaterialPageRoute(
                  builder: (_) => IconPickerScreen(
                    name: name,
                    selected: icon,
                    color: shownColor,
                  ),
                ),
              );
              if (picked != null) onChanged(picked.id, color);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  _IconTile(icon: shownIcon, tint: tint, size: 56),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          icon == null ? l.groupIconAutomatic : iconName,
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          icon == null
                              ? l.groupIconAutomaticNow(iconName)
                              : l.groupIconChoose,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(l.groupLookColor, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            swatch(null),
            for (final c in GroupColor.pickerOrder) swatch(c),
          ],
        ),
      ],
    );
  }
}

/// An icon on the group's colour, or on a plain surface before it has one.
class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon, required this.tint, required this.size});

  final String icon;
  final GroupTint? tint;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: tint?.fade(),
        color: tint == null ? scheme.surfaceContainerHighest : null,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(
        groupIconGlyph(icon),
        size: size * 0.55,
        color: tint?.onTint ?? scheme.onSurfaceVariant,
      ),
    );
  }
}

/// What the icon picker returns: an icon id, or null for the automatic one.
/// The picker returns no choice at all when it is left without one.
class IconChoice {
  const IconChoice(this.id);
  final String? id;
}

/// The icons of each section, in the order of [groupIcons].
final _iconsBySection = {
  for (final s in IconSection.values)
    s: [
      for (final i in groupIcons)
        if (i.section == s) i,
    ],
};

/// Picks a group's icon from the whole set, by section or by searching in
/// English or German. The automatic one comes first.
class IconPickerScreen extends StatefulWidget {
  const IconPickerScreen({
    super.key,
    required this.name,
    required this.selected,
    required this.color,
  });

  /// The group's name, for the automatic icon.
  final String name;

  /// The icon picked so far, null for the automatic one.
  final String? selected;
  final GroupColor? color;

  @override
  State<IconPickerScreen> createState() => _IconPickerScreenState();
}

class _IconPickerScreenState extends State<IconPickerScreen> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final tint = widget.color == null
        ? null
        : GroupTint.ofContext(context, widget.color!);
    final query = _query.text.trim();
    final results = query.isEmpty ? null : searchIcons(query);

    Widget cell(GroupIconInfo i) {
      final selected = i.id == widget.selected;
      final label = i.label(lang);
      return Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        child: Tooltip(
          message: label,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => Navigator.pop(context, IconChoice(i.id)),
            child: Container(
              decoration: selected
                  ? BoxDecoration(
                      color: tint?.tint ?? theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: theme.colorScheme.onSurface,
                        width: 2,
                      ),
                    )
                  : null,
              child: Icon(
                groupIconGlyph(i.id),
                size: 28,
                color: selected
                    ? tint?.onTint ?? theme.colorScheme.onPrimaryContainer
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }

    Widget grid(List<GroupIconInfo> icons) => SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 60,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, n) => cell(icons[n]),
          childCount: icons.length,
        ),
      ),
    );

    Widget heading(String text) => SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: Text(text, style: theme.textTheme.titleSmall),
      ),
    );

    final auto = automaticIcon(widget.name);
    return Scaffold(
      appBar: AppBar(title: Text(l.groupIconChoose)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _query,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: l.groupIconSearch,
                border: const OutlineInputBorder(),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: l.groupIconSearchClear,
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(_query.clear),
                      ),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                if (results == null) ...[
                  SliverToBoxAdapter(
                    child: ListTile(
                      leading: _IconTile(icon: auto, tint: tint, size: 44),
                      title: Text(l.groupIconAutomatic),
                      subtitle: Text(
                        l.groupIconAutomaticNow(groupIconLabel(auto, context)),
                      ),
                      selected: widget.selected == null,
                      trailing: widget.selected == null
                          ? const Icon(Icons.check)
                          : null,
                      onTap: () =>
                          Navigator.pop(context, const IconChoice(null)),
                    ),
                  ),
                  for (final s in IconSection.values) ...[
                    heading(iconSectionName(s, l)),
                    grid(_iconsBySection[s]!),
                  ],
                ] else if (results.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        l.groupIconNoneFound(query),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                  )
                else ...[
                  heading(l.groupIconResults(results.length)),
                  grid(results),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Where the icon, colour and picture of a group are changed.
class GroupLookScreen extends StatefulWidget {
  const GroupLookScreen({super.key, required this.app, required this.groupId});
  final AppController app;
  final String groupId;

  @override
  State<GroupLookScreen> createState() => _GroupLookScreenState();
}

class _GroupLookScreenState extends State<GroupLookScreen> {
  bool _picking = false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.app,
    builder: (context, _) {
      final l = AppLocalizations.of(context)!;
      final g = widget.app.group(widget.groupId);
      if (g == null) return const Scaffold(body: SizedBox());
      final s = g.state;
      final picture = widget.app.pictureOf(widget.groupId);
      return Scaffold(
        appBar: AppBar(title: Text(l.groupLook)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: GroupAvatar(state: s, picture: picture, size: 96),
            ),
            const SizedBox(height: 24),
            GroupLookPicker(
              groupId: g.groupId,
              name: s.name,
              icon: s.pickedIcon,
              color: s.pickedColor,
              onChanged: (i, c) => widget.app.styleGroup(g, i, c),
            ),
            const SizedBox(height: 24),
            Text(l.groupPicture, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              l.groupPictureShared,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            // Only Android can make a picture small enough to share. On
            // other phones a picture set by a member still shows.
            if (canSharePictures) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(l.receiptFromGallery),
                enabled: !_picking,
                onTap: () => _pick(g, ImageSource.gallery),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.photo_camera_outlined),
                title: Text(l.receiptTakePhoto),
                enabled: !_picking,
                onTap: () => _pick(g, ImageSource.camera),
              ),
            ],
            if (picture != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.hide_image_outlined),
                title: Text(l.groupPictureRemove),
                onTap: () => widget.app.removePicture(g.groupId),
              ),
          ],
        ),
      );
    },
  );

  Future<void> _pick(GroupReplica g, ImageSource source) async {
    final l = AppLocalizations.of(context)!;
    setState(() => _picking = true);
    XFile? photo;
    try {
      photo = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1920,
        requestFullMetadata: false,
      );
      if (photo == null) return;
      final bytes = await _picture.invokeMethod<Uint8List>('shrink', {
        'path': photo.path,
      });
      if (bytes == null || bytes.isEmpty || bytes.length > maxPictureBytes) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(l.groupPictureTooBig)));
        }
        return;
      }
      await widget.app.setPicture(g.groupId, bytes);
    } on PlatformException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            source == ImageSource.camera && e.code != 'unreadable'
                ? l.receiptNoCamera
                : l.groupPictureTooBig,
          ),
        ),
      );
    } finally {
      // The picker's copy in the cache. The group keeps the small one.
      if (photo != null) {
        try {
          await File(photo.path).delete();
        } on FileSystemException {
          // Already gone.
        }
      }
      if (mounted) setState(() => _picking = false);
    }
  }
}
