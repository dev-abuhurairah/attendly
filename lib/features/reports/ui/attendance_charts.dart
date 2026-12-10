import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import 'package:attendly/core/theme/app_theme.dart';
import 'package:attendly/core/utils/formatters.dart';
import 'package:attendly/core/utils/motion.dart';
import 'package:attendly/widgets/animated_counter.dart';

class AttendanceDonutCard extends StatelessWidget {
  const AttendanceDonutCard({
    super.key,
    required this.present,
    required this.absent,
    required this.leave,
    required this.overallPercentage,
  });

  final int present;
  final int absent;
  final int leave;
  final double overallPercentage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = present + absent + leave;
    final animDuration = AppMotion.duration(context, AppMotion.medium);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Attendance Distribution',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                SizedBox(
                  width: 136,
                  height: 136,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      PieChart(
                        duration: animDuration,
                        curve: AppMotion.ease,
                        PieChartData(
                          sectionsSpace: 3,
                          centerSpaceRadius: 42,
                          startDegreeOffset: -90,
                          sections: total == 0
                              ? [
                                  PieChartSectionData(
                                    value: 1,
                                    color: theme.colorScheme.outlineVariant,
                                    radius: 20,
                                    showTitle: false,
                                  ),
                                ]
                              : [
                                  if (present > 0)
                                    PieChartSectionData(
                                      value: present.toDouble(),
                                      color: AppColors.present,
                                      radius: 22,
                                      showTitle: false,
                                    ),
                                  if (absent > 0)
                                    PieChartSectionData(
                                      value: absent.toDouble(),
                                      color: AppColors.absent,
                                      radius: 22,
                                      showTitle: false,
                                    ),
                                  if (leave > 0)
                                    PieChartSectionData(
                                      value: leave.toDouble(),
                                      color: AppColors.leave,
                                      radius: 22,
                                      showTitle: false,
                                    ),
                                ],
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedPercentText(
                            percentage: overallPercentage,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Present',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _LegendItem(
                        color: AppColors.present,
                        label: 'Present',
                        count: present,
                      ),
                      const SizedBox(height: 10),
                      _LegendItem(
                        color: AppColors.absent,
                        label: 'Absent',
                        count: absent,
                      ),
                      const SizedBox(height: 10),
                      _LegendItem(
                        color: AppColors.leave,
                        label: 'Leave',
                        count: leave,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    required this.count,
  });

  final Color color;
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const Spacer(),
        AnimatedIntCounter(
          value: count,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class BarChartPoint {
  const BarChartPoint({
    required this.label,
    required this.percentage,
  });

  final String label;
  final double percentage;
}

class AttendanceBarCard extends StatelessWidget {
  const AttendanceBarCard({
    super.key,
    required this.title,
    required this.points,
    required this.threshold,
  });

  final String title;
  final List<BarChartPoint> points;
  final double threshold;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (points.isEmpty) return const SizedBox.shrink();
    final visible = points.length > 10
        ? points.sublist(points.length - 10)
        : points;
    final animDuration = AppMotion.duration(context, AppMotion.medium);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 180,
              child: BarChart(
                duration: animDuration,
                curve: AppMotion.ease,
                BarChartData(
                  maxY: 100,
                  minY: 0,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: 25,
                    getDrawingHorizontalLine: (v) => FlLine(
                      color: theme.colorScheme.outlineVariant,
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 25,
                        reservedSize: 34,
                        getTitlesWidget: (val, meta) => Text(
                          '${val.toInt()}%',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (val, meta) {
                          final idx = val.toInt();
                          if (idx < 0 || idx >= visible.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              visible[idx].label,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                fontSize: 10,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: List.generate(visible.length, (i) {
                    final pct = visible[i].percentage.clamp(0.0, 100.0);
                    final isLow = pct < threshold;
                    return BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: pct,
                          width: visible.length <= 5 ? 24 : 14,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(6),
                          ),
                          color: isLow
                              ? AppColors.absent
                              : theme.colorScheme.primary,
                          backDrawRodData: BackgroundBarChartRodData(
                            show: true,
                            toY: 100,
                            color: theme.colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.45),
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AnimatedAttendanceProgressBar extends StatelessWidget {
  const AnimatedAttendanceProgressBar({
    super.key,
    required this.percentage,
    required this.isBelowThreshold,
  });

  final double percentage;
  final bool isBelowThreshold;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final duration = AppMotion.duration(context, AppMotion.medium);
    final barColor =
        isBelowThreshold ? AppColors.absent : theme.colorScheme.primary;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: (percentage / 100.0).clamp(0.0, 1.0)),
      duration: duration,
      curve: AppMotion.ease,
      builder: (_, value, _) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: value,
            minHeight: 7,
            backgroundColor:
                theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        );
      },
    );
  }
}

String shortDateLabel(String isoDate) {
  final parsed = DateTime.tryParse(isoDate);
  if (parsed == null) return isoDate;
  return '${parsed.day}/${parsed.month}';
}

String shortSubjectLabel(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  if (words.length >= 2) {
    return words.take(3).map((w) => w.isNotEmpty ? w[0].toUpperCase() : '').join();
  }
  return name.length > 5 ? name.substring(0, 5) : name;
}

String percentText(double val) => AppFormatters.formatPercent(val);
