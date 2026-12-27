import 'package:material_ui/material_ui.dart';

import '../core/group_stats.dart';
import '../l10n/app_localizations.dart';
import '../state/app_controller.dart';
import 'format.dart';
import 'group_look.dart';

/// The top of a group: its background picture with a dark
/// fade, or the icon of its kind large and faint on its colour, then what was spent in
/// total and today and what you owe. It folds away to the bar with the
/// name and the tabs as the list scrolls.
class GroupHeader extends StatelessWidget {
  const GroupHeader({
    super.key,
    required this.app,
    required this.groupId,
    required this.joined,
    required this.actions,
    required this.tabs,
    this.tabLabels = const [],
  });

  final AppController app;
  final String groupId;
  final bool joined;
  final List<Widget> actions;
  final List<Widget> tabs;

  /// The texts of [tabs], to tell whether they fit side by side. If not,
  /// the tab bar scrolls.
  final List<String> tabLabels;

  static const _tabsHeight = 48.0;

  /// Whether every tab label fits in an equal part of the width, with the
  /// tab bar's padding of 16 on each side.
  bool _tabsFit(BuildContext context) {
    if (tabLabels.isEmpty) return true;
    final style = Theme.of(context).textTheme.titleSmall;
    final part = MediaQuery.sizeOf(context).width / tabLabels.length;
    for (final label in tabLabels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      if (width + 32 > part) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final s = app.group(groupId)!.state;
    final picture = app.pictureOf(groupId);
    final withPicture = picture != null;
    final tint = GroupTint.ofContext(context, s.color);
    // With a picture, the dark tint under white text once folded away.
    final bg = withPicture ? Color(s.color.dark) : tint.tint;
    final fg = withPicture ? Colors.white : tint.onTint;
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final tiles = 24 + 40 * scale;
    final stats = joined
        ? GroupStats.of(s, app.me.publicKeyHex, DateTime.now())
        : null;

    return SliverAppBar(
      pinned: true,
      expandedHeight: kToolbarHeight + _tabsHeight + 24 + tiles + 24,
      backgroundColor: bg,
      foregroundColor: fg,
      iconTheme: IconThemeData(color: fg),
      actionsIconTheme: IconThemeData(color: fg),
      title: Text(s.name.isEmpty ? l.groupJoining : s.name),
      actions: actions,
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.parallax,
        background: Stack(
          fit: StackFit.expand,
          children: [
            // The kind is shown by its icon only, which screen readers skip,
            // so they hear its name here.
            Semantics(
              label: groupTypeName(s.type, l),
              child: const SizedBox.expand(),
            ),
            if (withPicture)
              // At most 960 pixels wide, see PictureShrink.
              Image.memory(
                picture,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                gaplessPlayback: true,
              )
            else ...[
              // The tint fades out towards the page below.
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: tint.fade(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
              PositionedDirectional(
                end: -16,
                bottom: _tabsHeight - 44,
                child: GroupMark(type: s.type, size: 230, color: tint.mark),
              ),
            ],
            if (withPicture)
              // Dark at the top for the bar and at the bottom for the
              // figures, so both read on any picture.
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x99000000),
                      Color(0x14000000),
                      Color(0x66000000),
                      Color(0xCC000000),
                    ],
                    stops: [0, 0.35, 0.6, 1],
                  ),
                ),
              ),
            if (stats != null)
              PositionedDirectional(
                start: 16,
                end: 16,
                bottom: _tabsHeight + 12,
                child: Row(
                  children: [
                    _Stat(
                      background: withPicture ? null : tint.tile,
                      label: l.groupStatTotal,
                      value: formatMoney(stats.total, s.currency, l),
                      fg: fg,
                    ),
                    const SizedBox(width: 8),
                    _Stat(
                      background: withPicture ? null : tint.tile,
                      label: l.groupStatToday,
                      value: formatMoney(stats.today, s.currency, l),
                      fg: fg,
                    ),
                    const SizedBox(width: 8),
                    _Stat(
                      background: withPicture ? null : tint.tile,
                      label: stats.balance < 0
                          ? l.groupStatYouOwe
                          : stats.balance > 0
                          ? l.groupStatOwed
                          : l.homeSettledUp,
                      value: formatMoney(stats.balance.abs(), s.currency, l),
                      fg: fg,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      bottom: TabBar(
        tabs: tabs,
        isScrollable: !_tabsFit(context),
        tabAlignment: _tabsFit(context) ? null : TabAlignment.start,
        labelColor: fg,
        unselectedLabelColor: fg.withValues(alpha: 0.75),
        indicatorColor: fg,
        dividerColor: Colors.transparent,
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.fg,
    this.background,
  });
  final String label;
  final Color? background;
  final String value;
  final Color fg;

  @override
  Widget build(BuildContext context) => Expanded(
    child: StatTile(label: label, value: value, fg: fg, background: background),
  );
}

/// A figure on a group's tint, a small label above the value on a faint
/// frame, as in the group header and on the group cards.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.fg,
    this.value,
    this.valueColor,
    this.trailing,
    this.background,
    this.caption,
    this.spokenLabel,
  });

  /// What screen readers say for [label], when it is short for something,
  /// as "Ø pro Tag".
  final String? spokenLabel;

  /// A small line under [value], such as the date it belongs to.
  final String? caption;

  /// The frame, see GroupTint.tile. A faint [fg] if null.
  final Color? background;

  final String label;

  /// The figure under the label, if any.
  final String? value;

  /// Text and frame on the tint.
  final Color fg;

  /// The colour of [value], [fg] if null.
  final Color? valueColor;

  /// Shown at the end, such as a tick.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      label: [spokenLabel ?? label, ?value, ?caption].join(', '),
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: background ?? fg.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.labelMedium?.copyWith(
                      color: value == null ? fg : fg.withValues(alpha: 0.85),
                    ),
                  ),
                  if (value case final v?)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        v,
                        maxLines: 1,
                        style: text.titleMedium?.copyWith(
                          color: valueColor ?? fg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (caption case final c?)
                    Text(
                      c,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelSmall?.copyWith(
                        color: fg.withValues(alpha: 0.85),
                      ),
                    ),
                ],
              ),
            ),
            if (trailing case final t?) ...[const SizedBox(width: 6), t],
          ],
        ),
      ),
    );
  }
}
