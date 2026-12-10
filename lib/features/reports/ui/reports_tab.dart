import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:attendly/core/utils/formatters.dart';
import 'package:attendly/core/utils/motion.dart';
import 'package:attendly/data/db/app_database.dart';
import 'package:attendly/data/models/report_models.dart';
import 'package:attendly/data/providers/database_provider.dart';
import 'package:attendly/features/attendance/ui/subject_lectures_screen.dart';
import 'package:attendly/features/reports/ui/attendance_charts.dart';
import 'package:attendly/features/reports/ui/report_detail_screen.dart';
import 'package:attendly/features/section/logic/section_providers.dart';
import 'package:attendly/widgets/animated_empty_state.dart';
import 'package:attendly/widgets/skeleton_shimmer.dart';

final _sectionOverviewProvider =
    FutureProvider.family<SemesterReportData?, int>((ref, sectionId) {
  final db = ref.watch(databaseProvider);
  return db.getSemesterSectionReport(sectionId);
});

class ReportsTab extends ConsumerWidget {
  const ReportsTab({super.key, required this.sectionId});

  final int sectionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final subjectsAsync = ref.watch(subjectsBySectionProvider(sectionId));
    final overviewAsync = ref.watch(_sectionOverviewProvider(sectionId));
    final threshold = ref.watch(thresholdProvider);
    final reduce = AppMotion.reduceMotion(context);

    return subjectsAsync.when(
      loading: () => const SkeletonCardList(itemCount: 4, itemHeight: 90),
      error: (err, _) => Center(child: Text('Error loading reports: $err')),
      data: (subjects) {
        if (subjects.isEmpty) {
          return const AnimatedEmptyState(
            icon: Icons.bar_chart_rounded,
            title: 'No reports yet',
            subtitle:
                'Add subjects and record at least one lecture to view reports and statistics.',
          );
        }

        final overview = overviewAsync.value;

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(_sectionOverviewProvider(sectionId));
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              // Full Semester Report Card (Primary Report Entry)
              Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () async {
                    await Navigator.of(context).push(
                      SharedAxisPageRoute(
                        builder: (_) =>
                            ReportDetailScreen.semester(sectionId: sectionId),
                      ),
                    );
                    ref.invalidate(_sectionOverviewProvider(sectionId));
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Icons.summarize_outlined,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Full Semester Report',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'All ${subjects.length} subjects combined â€¢ PDF, Excel, PNG',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  ),
                ),
              ),

              if (overview != null && overview.totalLectures > 0) ...[
                const SizedBox(height: 12),
                AttendanceDonutCard(
                  present: overview.totalPresent,
                  absent: overview.totalAbsent,
                  leave: overview.totalLeave,
                  overallPercentage: overview.overallPercentage,
                ),
                const SizedBox(height: 12),
                AttendanceBarCard(
                  title: 'Subject Attendance Rates',
                  threshold: threshold,
                  points: overview.subjectBreakdowns
                      .map(
                        (b) => BarChartPoint(
                          label: shortSubjectLabel(b.subject.name),
                          percentage: b.rate,
                        ),
                      )
                      .toList(),
                ),
              ],

              const SizedBox(height: 20),
              Text(
                'Subject & Lecture Reports',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              ...subjects.asMap().entries.map((entry) {
                final index = entry.key;
                final subject = entry.value;
                final card = Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _SubjectReportTile(
                    sectionId: sectionId,
                    subject: subject,
                    onOpenSubjectReport: () async {
                      await Navigator.of(context).push(
                        SharedAxisPageRoute(
                          builder: (_) => ReportDetailScreen.subject(
                            subjectId: subject.id,
                          ),
                        ),
                      );
                      ref.invalidate(_sectionOverviewProvider(sectionId));
                    },
                    onOpenLectures: () {
                      Navigator.of(context).push(
                        SharedAxisPageRoute(
                          builder: (_) => SubjectLecturesScreen(
                            sectionId: sectionId,
                            subject: subject,
                          ),
                        ),
                      );
                    },
                  ),
                );
                if (reduce || index >= 10) return card;
                return card.animate().fadeIn(
                      duration: AppMotion.fast,
                      delay: Duration(milliseconds: 30 * index),
                    );
              }),
            ],
          ),
        );
      },
    );
  }
}

class _SubjectReportTile extends ConsumerWidget {
  const _SubjectReportTile({
    required this.sectionId,
    required this.subject,
    required this.onOpenSubjectReport,
    required this.onOpenLectures,
  });

  final int sectionId;
  final Subject subject;
  final VoidCallback onOpenSubjectReport;
  final VoidCallback onOpenLectures;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final lectures =
        ref.watch(lecturesBySubjectProvider(subject.id)).value ?? const [];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        subject.name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${lectures.length} ${lectures.length == 1 ? 'lecture' : 'lectures'} recorded',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.tonal(
                  onPressed: onOpenSubjectReport,
                  child: const Text('Semester'),
                ),
              ],
            ),
            if (lectures.isNotEmpty) ...[
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ...lectures.take(5).map(
                          (l) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ActionChip(
                              avatar: const Icon(
                                Icons.receipt_long_outlined,
                                size: 16,
                              ),
                              label: Text(
                                AppFormatters.displayIsoDate(l.lecture.date),
                              ),
                              onPressed: () {
                                Navigator.of(context).push(
                                  SharedAxisPageRoute(
                                    builder: (_) => ReportDetailScreen.lecture(
                                      lectureId: l.lecture.id,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                    if (lectures.length > 5)
                      TextButton(
                        onPressed: onOpenLectures,
                        child: const Text('All lectures'),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
