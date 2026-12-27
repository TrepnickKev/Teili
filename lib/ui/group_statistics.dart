import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/group_spending.dart';
import '../core/group_state.dart';
import '../l10n/app_localizations.dart';
import 'avatar.dart';
import 'format.dart';
import 'group_header.dart';
import 'group_look.dart';

/// The Statistics tab of a group: the spending over time, by category and
/// by person, worked out on the phone from the bills.
class GroupStatistics extends StatelessWidget {
  const GroupStatistics({super.key, required this.state});

  final GroupState state;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final stats = GroupSpending.of(state);
    if (stats.bills == 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(l.statsEmpty, textAlign: TextAlign.center),
        ),
      );
    }
    final tint = GroupTint.ofContext(context, state.color);
    final bar = _barColor(tint.tint, theme.brightness);
    String money(int v) => formatMoney(v, state.currency, l);
    String name(String id) => state.members[id]?.name ?? '?';
    final onSurface = theme.colorScheme.onSurface;

    Widget heading(String text) => Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 24, 16, 8),
      child: Text(text, style: theme.textTheme.titleSmall),
    );

    return ListView(
      padding: const EdgeInsets.only(top: 12, bottom: 88),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: StatTile(
                  label: l.groupStatTotal,
                  value: money(stats.total),
                  fg: onSurface,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatTile(
                  label: l.statsBills,
                  value: '${stats.bills}',
                  fg: onSurface,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatTile(
                  label: l.statsAverage,
                  value: money(stats.average),
                  fg: onSurface,
                ),
              ),
            ],
          ),
        ),
        heading(stats.byMonth ? l.statsByMonth : l.statsByDay),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _PeriodChart(
            periods: stats.periods,
            byMonth: stats.byMonth,
            color: bar,
            label: (p) =>
                '${_periodName(p, stats.byMonth, l)}, ${money(p.amount)}',
            short: (p) => _periodShort(p, stats.byMonth, l),
          ),
        ),
        heading(l.statsByCategory),
        for (final c in stats.byCategory)
          _ShareRow(
            title: c.category?.name ?? l.statsNoCategory,
            detail: l.statsBillCount(c.bills),
            amount: money(c.amount),
            percent: _percent(c.amount, stats.total, l),
            fraction: c.amount / stats.total,
            color: bar,
          ),
        heading(l.statsByPerson),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
          child: Text(
            l.statsPersonNote,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        for (final p in stats.byPerson)
          _ShareRow(
            leading: MemberAvatar(p.member, size: 32),
            title: name(p.member),
            detail: l.statsPaid(money(p.paid)),
            amount: l.statsShare(money(p.share)),
            percent: _percent(p.share, stats.total, l),
            fraction: p.share / stats.total,
            secondFraction: p.paid / stats.total,
            color: bar,
          ),
      ],
    );
  }

  /// A bar in the hue of the group's tint, deep enough to stand out from
  /// the page in either theme.
  static Color _barColor(Color tint, Brightness brightness) {
    final hsl = HSLColor.fromColor(tint);
    return hsl
        .withSaturation(hsl.saturation.clamp(0.35, 0.6))
        .withLightness(brightness == Brightness.dark ? 0.62 : 0.5)
        .toColor();
  }

  static String _percent(int part, int total, AppLocalizations l) =>
      NumberFormat.percentPattern(l.localeName).format(part / total);

  static String _periodName(
    SpendingPeriod p,
    bool byMonth,
    AppLocalizations l,
  ) => byMonth
      ? DateFormat.yMMMM(l.localeName).format(p.start)
      : DateFormat.yMMMMd(l.localeName).format(p.start);

  static String _periodShort(
    SpendingPeriod p,
    bool byMonth,
    AppLocalizations l,
  ) => byMonth
      ? DateFormat.MMM(l.localeName).format(p.start)
      : DateFormat.Md(l.localeName).format(p.start);
}

/// Bars for each day or month, the tallest at full height, with the first
/// and last period named under them.
class _PeriodChart extends StatelessWidget {
  const _PeriodChart({
    required this.periods,
    required this.byMonth,
    required this.color,
    required this.label,
    required this.short,
  });

  final List<SpendingPeriod> periods;
  final bool byMonth;
  final Color color;
  final String Function(SpendingPeriod) label;
  final String Function(SpendingPeriod) short;

  static const height = 120.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final top = periods.fold(0, (m, p) => p.amount > m ? p.amount : m);
    final small = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final p in periods)
                Expanded(
                  child: Semantics(
                    label: label(p),
                    excludeSemantics: true,
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: periods.length > 20 ? 1 : 3,
                      ),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          // A sliver for empty periods, so the time line
                          // still shows.
                          height: top == 0
                              ? 2
                              : (height * p.amount / top).clamp(2, height),
                          decoration: BoxDecoration(
                            color: p.amount == 0
                                ? theme.colorScheme.outlineVariant
                                : color,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        ExcludeSemantics(
          child: Row(
            children: [
              Text(short(periods.first), style: small),
              const Spacer(),
              if (periods.length > 1) Text(short(periods.last), style: small),
            ],
          ),
        ),
      ],
    );
  }
}

/// A name with its amount and part of the whole, and a bar for that part.
/// [secondFraction] adds a thinner bar below, for what a person paid.
class _ShareRow extends StatelessWidget {
  const _ShareRow({
    required this.title,
    required this.detail,
    required this.amount,
    required this.percent,
    required this.fraction,
    required this.color,
    this.secondFraction,
    this.leading,
  });

  final String title;
  final String detail;
  final String amount;
  final String percent;
  final double fraction;
  final double? secondFraction;
  final Color color;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final track = theme.colorScheme.surfaceContainerHighest;
    Widget barOf(double f, double thickness, Color c) => ClipRRect(
      borderRadius: BorderRadius.circular(thickness / 2),
      child: SizedBox(
        height: thickness,
        child: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: track)),
            FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: f.clamp(0.0, 1.0),
              heightFactor: 1,
              child: ColoredBox(color: c),
            ),
          ],
        ),
      ),
    );
    return Semantics(
      label: '$title, $amount, $percent, $detail',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            if (leading case final w?) ...[w, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        amount,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          detail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        percent,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  barOf(fraction, 8, color),
                  if (secondFraction case final f?) ...[
                    const SizedBox(height: 3),
                    barOf(f, 4, color.withValues(alpha: 0.5)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
