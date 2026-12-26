import 'package:asodya_ui/asodya_ui.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/presentation/components/premium_hover_card.dart';
import 'package:flutter/material.dart';

/// Top block of the study dashboard: interactive summary of the user's
/// studies with crisp Asodya v3 Fluent 2 / Carbon surfaces and Cyber 3D empty
/// state when no studies exist yet.
class CompletedMetricsBanner extends StatelessWidget {
  const CompletedMetricsBanner({
    super.key,
    required this.totalStudies,
    required this.standbyCount,
    required this.completedQuizzesCount,
    required this.totalSizeBytes,
    required this.activityDates,
    required this.isDesktop,
    this.onTapCompletedQuizzes,
  });

  final int totalStudies;
  final int standbyCount;
  final int? completedQuizzesCount;
  final int? totalSizeBytes;
  final List<DateTime> activityDates;
  final bool isDesktop;
  final VoidCallback? onTapCompletedQuizzes;

  @override
  Widget build(BuildContext context) {
    final colors = AsodyaThemeExtension.of(context).colors;

    return AsodyaCard(
      accentEdge: AsodyaAccentEdge.left,
      accentColor: colors.brandPurple,
      maxWidth: null,
      padding: EdgeInsets.all(isDesktop ? 22 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AsodyaIcon(
                AsodyaIcons.chartBar,
                color: colors.brandPurple,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr('completedMetrics'),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: isDesktop ? 19 : 16,
                  ),
                ),
              ),
              AsodyaBadge(
                label: context.tr('cortexConnected'),
                tone: AsodyaBadgeTone.success,
                showDot: true,
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (totalStudies == 0) ...[
            AsodyaEmptyState(
              state: AsodyaVisualState.analytics,
              title: context.tr('dashboardEmptyState'),
              size: isDesktop ? AsodyaStateSize.auto : AsodyaStateSize.compact,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            const SizedBox(height: 12),
            _completedQuizzesTile(context),
          ] else
            _buildPopulated(context),
        ],
      ),
    );
  }

  Widget _buildPopulated(BuildContext context) {
    final sizeMb = totalSizeBytes == null
        ? '-'
        : '${(totalSizeBytes! / (1024 * 1024)).toStringAsFixed(1)} MB';

    final metricTiles = [
      _MetricTile(
        icon: AsodyaIcons.folder,
        label: context.tr('studyNotebooksLabel'),
        value: '$totalStudies',
        isDesktop: isDesktop,
      ),
      _MetricTile(
        icon: AsodyaIcons.data,
        label: context.tr('storageUsedLabel'),
        value: sizeMb,
        isDesktop: isDesktop,
      ),
      _completedQuizzesTile(context),
    ];

    final Widget tilesLayout = isDesktop
        ? Wrap(spacing: 12, runSpacing: 12, children: metricTiles)
        : LayoutBuilder(
            builder: (context, constraints) {
              final itemWidth = (constraints.maxWidth - 10) / 2;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: metricTiles
                    .map((tile) => SizedBox(width: itemWidth, child: tile))
                    .toList(),
              );
            },
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ActivityBarChart(dates: activityDates, isDesktop: isDesktop),
        const SizedBox(height: 20),
        tilesLayout,
      ],
    );
  }

  Widget _completedQuizzesTile(BuildContext context) => _MetricTile(
    icon: AsodyaIcons.checkCircle,
    label: context.tr('completedQuizzesLabel'),
    value: completedQuizzesCount == null
        ? context.tr('unavailable')
        : '$completedQuizzesCount',
    isDesktop: isDesktop,
    onTap: onTapCompletedQuizzes,
    tooltip: onTapCompletedQuizzes == null
        ? null
        : context.tr('viewCompletedQuizzes'),
  );
}

class _DayBucket {
  const _DayBucket({required this.day, required this.count});
  final DateTime day;
  final int count;
}

class _ActivityBarChart extends StatefulWidget {
  const _ActivityBarChart({required this.dates, required this.isDesktop});

  final List<DateTime> dates;
  final bool isDesktop;

  @override
  State<_ActivityBarChart> createState() => _ActivityBarChartState();
}

class _ActivityBarChartState extends State<_ActivityBarChart> {
  int get _daySpan => widget.isDesktop ? 14 : 7;
  int? _hoveredIndex;

  List<_DayBucket> _buckets() {
    final span = _daySpan;
    final today = DateTime.now();
    final startDay = DateTime(
      today.year,
      today.month,
      today.day,
    ).subtract(Duration(days: span - 1));
    final counts = List<int>.filled(span, 0);
    for (final date in widget.dates) {
      final day = DateTime(date.year, date.month, date.day);
      final index = day.difference(startDay).inDays;
      if (index >= 0 && index < span) counts[index]++;
    }
    return [
      for (var i = 0; i < span; i++)
        _DayBucket(
          day: startDay.add(Duration(days: i)),
          count: counts[i],
        ),
    ];
  }

  String _shortDate(DateTime day) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[day.month - 1]} ${day.day}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = AsodyaThemeExtension.of(context).colors;
    final buckets = _buckets();
    final maxCount = buckets.fold<int>(1, (m, b) => b.count > m ? b.count : m);

    return SizedBox(
      height: 176,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('studiesActivityLabel'),
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: colors.inkMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < buckets.length; i++)
                  Expanded(
                    child: _BarColumn(
                      bucket: buckets[i],
                      maxCount: maxCount,
                      hovered: _hoveredIndex == i,
                      dateLabel: _shortDate(buckets[i].day),
                      onHoverChanged: (hovered) =>
                          setState(() => _hoveredIndex = hovered ? i : null),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BarColumn extends StatelessWidget {
  const _BarColumn({
    required this.bucket,
    required this.maxCount,
    required this.hovered,
    required this.dateLabel,
    required this.onHoverChanged,
  });

  final _DayBucket bucket;
  final int maxCount;
  final bool hovered;
  final String dateLabel;
  final ValueChanged<bool> onHoverChanged;

  @override
  Widget build(BuildContext context) {
    final colors = AsodyaThemeExtension.of(context).colors;
    final fraction = maxCount == 0 ? 0.0 : bucket.count / maxCount;

    return Tooltip(
      message: '$dateLabel \u00B7 ${bucket.count}',
      child: MouseRegion(
        onEnter: (_) => onHoverChanged(true),
        onExit: (_) => onHoverChanged(false),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (bucket.count > 0)
                Text(
                  '${bucket.count}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: hovered ? colors.brandPurple : colors.inkMuted,
                  ),
                ),
              const SizedBox(height: 4),
              Expanded(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: fraction),
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) => FractionallySizedBox(
                    alignment: Alignment.bottomCenter,
                    heightFactor: value.clamp(0.04, 1.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: hovered
                            ? colors.brandPurple
                            : colors.brandPurple.withValues(
                                alpha: bucket.count == 0 ? 0.12 : 0.65,
                              ),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(AsodyaRadius.tag),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                dateLabel,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: 9,
                  color: colors.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.isDesktop,
    this.onTap,
    this.tooltip,
  });

  final AsodyaIconData icon;
  final String label;
  final String value;
  final bool isDesktop;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final colors = AsodyaThemeExtension.of(context).colors;

    final tile = PremiumHoverCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderRadius: AsodyaRadius.card,
      width: isDesktop ? 210 : null,
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AsodyaIcon(icon, color: colors.brandPurple, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: isDesktop ? 16 : 14,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.inkMuted,
                    fontSize: isDesktop ? 12 : 11,
                  ),
                ),
              ],
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 6),
            AsodyaIcon(
              AsodyaIcons.chevronRight,
              size: 14,
              color: colors.inkMuted,
            ),
          ],
        ],
      ),
    );

    if (tooltip == null) return tile;
    return Tooltip(message: tooltip!, child: tile);
  }
}
