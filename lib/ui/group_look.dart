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

/// The icon of a kind of group, sized and coloured like an [Icon]. Family
/// is drawn here, as mother, father and child, because Material's own
/// family icon looks like a restroom sign.
class GroupTypeIcon extends StatelessWidget {
  const GroupTypeIcon(this.type, {super.key, this.size, this.color});

  final GroupType type;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (type != GroupType.family) {
      return Icon(groupTypeIcon(type), size: size, color: color);
    }
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24;
    return SizedBox.square(
      dimension: s,
      child: CustomPaint(
        painter: _FamilyPainter(
          color ?? theme.color ?? const Color(0xFF000000),
        ),
      ),
    );
  }
}

/// Father, a smaller child and mother with a bun, filled and rounded like
/// the Material icons, on their 24 by 24 grid.
class _FamilyPainter extends CustomPainter {
  const _FamilyPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final p = Paint()
      ..color = color
      ..isAntiAlias = true;
    RRect body(double l, double t, double r, double top) =>
        RRect.fromLTRBAndCorners(
          l,
          t,
          r,
          21.5,
          topLeft: Radius.circular(top),
          topRight: Radius.circular(top),
          bottomLeft: const Radius.circular(1.2),
          bottomRight: const Radius.circular(1.2),
        );
    // Father, the tallest.
    canvas.drawCircle(const Offset(5.8, 4.6), 2.5, p);
    canvas.drawRRect(body(2.4, 8.2, 9.2, 3.2), p);
    // Child, in the middle.
    canvas.drawCircle(const Offset(12, 11.6), 1.8, p);
    canvas.drawRRect(body(10.2, 14.6, 13.8, 1.8), p);
    // Mother, a little shorter, with a bun.
    canvas.drawCircle(const Offset(18.2, 5.6), 2.4, p);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(20.4, 3.6), width: 2.2, height: 2.6),
      p,
    );
    canvas.drawRRect(body(14.8, 9.2, 21.6, 3.2), p);
  }

  @override
  bool shouldRepaint(_FamilyPainter old) => old.color != color;
}

IconData groupTypeIcon(GroupType t) => switch (t) {
  GroupType.travel => Icons.flight,
  GroupType.trip => Icons.directions_car,
  GroupType.home => Icons.home,
  GroupType.couple => Icons.favorite,
  // Drawn by [GroupTypeIcon] instead, see _FamilyPainter.
  GroupType.family => Icons.family_restroom,
  GroupType.friends => Icons.groups,
  GroupType.party => Icons.celebration,
  GroupType.food => Icons.restaurant,
  GroupType.sports => Icons.sports_soccer,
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
};

/// How a group's colour is painted in one theme. The way the text colour is
/// found follows Caravella's GroupLook (MIT, see [GroupColor]).
class GroupTint {
  const GroupTint._(this.tint, this.onTint, this.faded);

  /// The soft tint itself, where the colour is strongest.
  final Color tint;

  /// Text and icons on [tint] and [faded]: a deep or a very light shade of
  /// the same hue, at least 4.5 to 1 on both.
  final Color onTint;

  /// Where the colour fades out, most of the way to [surface].
  final Color faded;

  /// The large icon in the background, the text colour made faint.
  Color get mark => onTint.withValues(alpha: 0.14);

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
        .withLightness(dark ? 0.92 : 0.15)
        .toColor();
    return GroupTint._(tint, onTint, Color.lerp(tint, surface, 0.6)!);
  }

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
        child: GroupTypeIcon(type, size: size, color: color),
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
            ? GroupTypeIcon(state.type, size: size * 0.55, color: tint.onTint)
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
    final ownColor = type.defaultColor ?? GroupColor.fromId(groupId);
    Widget swatch(GroupColor? c) {
      final shown = c ?? ownColor;
      final selected = c == color;
      final tint = GroupTint.ofContext(context, shown);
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
                color: tint.tint,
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
                  ? Icon(Icons.auto_awesome, size: 18, color: tint.onTint)
                  : selected
                  ? Icon(Icons.check, size: 20, color: tint.onTint)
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
                avatar: GroupTypeIcon(t, size: 18),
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
            for (final c in GroupColor.values) swatch(c),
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
