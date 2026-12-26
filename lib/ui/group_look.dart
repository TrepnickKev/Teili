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

IconData groupTypeIcon(GroupType t) => switch (t) {
  GroupType.travel => Icons.flight,
  GroupType.home => Icons.home,
  GroupType.couple => Icons.favorite,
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

final _schemes = <(GroupColor, Brightness), ColorScheme>{};

/// The tones of [c] for light or dark mode, from Material's own colour
/// system, so text on them always reads well.
ColorScheme groupScheme(GroupColor c, Brightness brightness) =>
    _schemes[(c, brightness)] ??= ColorScheme.fromSeed(
      seedColor: Color(c.seed),
      brightness: brightness,
      // Close to the seed, so the colours stay apart from each other.
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    );

/// The tone of a group's large background icon on [scheme]'s container
/// colour, the text colour made faint. Faint enough that text on top of it reads in both themes.
Color groupMarkColor(ColorScheme scheme) =>
    scheme.onPrimaryContainer.withValues(alpha: 0.16);

/// The icon of a group's kind, large and tilted, in the background of its
/// card and header. Decorative only, so screen readers skip it.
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
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Transform.rotate(
          // Leans towards the middle of the card on either side.
          angle: rtl ? 0.22 : -0.22,
          child: Icon(groupTypeIcon(type), size: size, color: color),
        ),
      ),
    );
  }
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
    final scheme = groupScheme(state.color, Theme.of(context).brightness);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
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
                color: scheme.onPrimaryContainer,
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
    final ownColor = type.defaultColor ?? GroupColor.fromId(groupId);
    Widget swatch(GroupColor? c) {
      final shown = c ?? ownColor;
      final selected = c == color;
      final scheme = groupScheme(shown, theme.brightness);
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
                color: scheme.primary,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? theme.colorScheme.onSurface
                      : Colors.transparent,
                  width: 3,
                ),
              ),
              child: c == null
                  ? Icon(Icons.auto_awesome, size: 18, color: scheme.onPrimary)
                  : selected
                  ? Icon(Icons.check, size: 20, color: scheme.onPrimary)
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
