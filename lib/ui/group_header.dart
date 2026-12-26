import 'package:material_ui/material_ui.dart';

import '../core/group_stats.dart';
import '../l10n/app_localizations.dart';
import '../state/app_controller.dart';
import 'format.dart';
import 'group_look.dart';

/// The top of a group: its background picture on this phone with a dark
/// fade, or the icon of its kind on its colour, then what was spent in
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
  });

  final AppController app;
  final String groupId;
  final bool joined;
  final List<Widget> actions;
  final List<Widget> tabs;

  static const _tabsHeight = 48.0;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final s = app.group(groupId)!.state;
    final picture = app.pictureOf(groupId);
    final withPicture = picture != null;
    final scheme = groupScheme(
      s.color,
      withPicture ? Brightness.dark : theme.brightness,
    );
    final bg = scheme.primaryContainer;
    final fg = withPicture ? Colors.white : scheme.onPrimaryContainer;
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final tiles = 24 + 40 * scale;
    final stats = joined
        ? GroupStats.of(s, app.me.publicKeyHex, DateTime.now())
        : null;

    return SliverAppBar(
      pinned: true,
      expandedHeight: kToolbarHeight + _tabsHeight + 24 + tiles + 72,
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
            if (withPicture)
              Image.file(
                picture,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                cacheWidth:
                    (MediaQuery.sizeOf(context).width *
                            MediaQuery.devicePixelRatioOf(context))
                        .round(),
              )
            else
              Positioned(
                left: 16,
                right: 16,
                bottom: _tabsHeight + 24 + tiles,
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        groupTypeIcon(s.type),
                        color: scheme.onPrimary,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        groupTypeName(s.type, l),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(color: fg),
                      ),
                    ),
                  ],
                ),
              ),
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
              Positioned(
                left: 16,
                right: 16,
                bottom: _tabsHeight + 12,
                child: Row(
                  children: [
                    _Stat(
                      label: l.groupStatTotal,
                      value: formatMoney(stats.total, s.currency, l),
                      fg: fg,
                    ),
                    const SizedBox(width: 8),
                    _Stat(
                      label: l.groupStatToday,
                      value: formatMoney(stats.today, s.currency, l),
                      fg: fg,
                    ),
                    const SizedBox(width: 8),
                    _Stat(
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
        labelColor: fg,
        unselectedLabelColor: fg.withValues(alpha: 0.75),
        indicatorColor: fg,
        dividerColor: Colors.transparent,
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.fg});
  final String label;
  final String value;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Semantics(
        label: '$label, $value',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: fg.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.labelMedium?.copyWith(
                  color: fg.withValues(alpha: 0.85),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  value,
                  maxLines: 1,
                  style: text.titleMedium?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
