import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/group_picture.dart' show maxPictureBytes;
import '../core/group_replica.dart';
import '../core/group_state.dart';
import '../l10n/app_localizations.dart';
import '../state/app_controller.dart';

/// Makes a picture small enough to share, see PictureShrink.kt.
const _picture = MethodChannel('teili/picture');

/// Whether this phone can choose a group picture, which needs
/// PictureShrink. Replaceable in tests.
bool canSharePictures = Platform.isAndroid;

IconData groupTypeIcon(GroupType t) => switch (t) {
  GroupType.travel => Icons.flight,
  GroupType.trip => Icons.directions_car,
  GroupType.home => Icons.home,
  GroupType.couple => Icons.favorite,
  GroupType.family => Icons.family_restroom,
  GroupType.friends => Icons.groups,
  GroupType.party => Icons.celebration,
  GroupType.food => Icons.restaurant,
  GroupType.sports => Icons.sports_soccer,
  GroupType.gaming => Icons.sports_esports,
  GroupType.crafts => Icons.palette,
  GroupType.handyman => Icons.handyman,
  GroupType.work => Icons.work,
  GroupType.other => Icons.category,
};

String groupTypeName(GroupType t, AppLocalizations l) => switch (t) {
  GroupType.travel => l.groupTypeTravel,
  GroupType.trip => l.groupTypeTrip,
  GroupType.home => l.groupTypeHome,
  GroupType.couple => l.groupTypeCouple,
  GroupType.family => l.groupTypeFamily,
  GroupType.friends => l.groupTypeFriends,
  GroupType.party => l.groupTypeParty,
  GroupType.food => l.groupTypeFood,
  GroupType.sports => l.groupTypeSports,
  GroupType.gaming => l.groupTypeGaming,
  GroupType.crafts => l.groupTypeCrafts,
  GroupType.handyman => l.groupTypeHandyman,
  GroupType.work => l.groupTypeWork,
  GroupType.other => l.groupTypeOther,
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

/// The icon of a group's kind, large and fading out towards the bottom, in
/// the background of its card and header. Decorative only, so screen
/// readers skip it.
class GroupMark extends StatelessWidget {
  const GroupMark({
    super.key,
    required this.type,
    required this.size,
    required this.color,
  });

  final GroupType type;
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
        child: Icon(groupTypeIcon(type), size: size, color: color),
      ),
    ),
  );
}

/// A group's round badge: its picture, or the icon of its kind
/// on its colour.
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
                groupTypeIcon(state.type),
                size: size * 0.55,
                color: tint.onTint,
              )
            : null,
      ),
    );
  }
}

/// Picks the kind of group and its colour. [color] null is the kind's own.
class GroupTypePicker extends StatelessWidget {
  const GroupTypePicker({
    super.key,
    required this.groupId,
    required this.type,
    required this.color,
    required this.onChanged,
  });

  final String groupId;
  final GroupType type;
  final GroupColor? color;
  final void Function(GroupType type, GroupColor? color) onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    // Other takes its colour from the group's id. A group not made yet has
    // none, so its swatch shows no colour rather than a wrong one.
    final ownColor =
        type.defaultColor ??
        (groupId.isEmpty ? null : GroupColor.fromId(groupId));
    Widget swatch(GroupColor? c) {
      final shown = c ?? ownColor;
      final selected = c == color;
      final tint = shown == null ? null : GroupTint.ofContext(context, shown);
      final fill = tint?.tint ?? theme.colorScheme.surfaceContainerHighest;
      final on = tint?.onTint ?? theme.colorScheme.onSurfaceVariant;
      return Semantics(
        button: true,
        selected: selected,
        label: c == null ? l.groupLookColorOfType : groupColorName(c, l),
        excludeSemantics: true,
        child: Tooltip(
          message: c == null ? l.groupLookColorOfType : groupColorName(c, l),
          child: InkResponse(
            onTap: () => onChanged(type, c),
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l.groupLookType, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final t in GroupType.values)
              ChoiceChip(
                avatar: Icon(groupTypeIcon(t), size: 18),
                showCheckmark: false,
                label: Text(groupTypeName(t, l)),
                selected: t == type,
                onSelected: (_) => onChanged(t, color),
              ),
          ],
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

/// Where the kind, colour and picture of a group are changed.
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
            GroupTypePicker(
              groupId: g.groupId,
              type: s.type,
              color: s.pickedColor,
              onChanged: (t, c) => widget.app.styleGroup(g, t, c),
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
