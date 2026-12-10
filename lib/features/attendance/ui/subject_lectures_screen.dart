import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:attendly/core/theme/app_theme.dart';
import 'package:attendly/core/utils/formatters.dart';
import 'package:attendly/core/utils/motion.dart';
import 'package:attendly/data/db/app_database.dart';
import 'package:attendly/data/providers/database_provider.dart';
import 'package:attendly/features/attendance/ui/take_attendance_screen.dart';
import 'package:attendly/features/reports/ui/report_detail_screen.dart';
import 'package:attendly/features/section/logic/section_providers.dart';
import 'package:attendly/widgets/animated_empty_state.dart';
import 'package:attendly/widgets/skeleton_shimmer.dart';

class SubjectLecturesScreen extends ConsumerWidget {
  const SubjectLecturesScreen({
    super.key,
    required this.sectionId,
    required this.subject,
  });

  final int sectionId;
  final Subject subject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final lecturesAsync = ref.watch(lecturesBySubjectProvider(subject.id));
    final reduce = AppMotion.reduceMotion(context);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(subject.name),
            Text(
              'Past Lectures',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: lecturesAsync.when(
        loading: () => const SkeletonCardList(itemCount: 5, itemHeight: 82),
        error: (err, _) => Center(child: Text('Error loading lectures: $err')),
        data: (lectures) {
          if (lectures.isEmpty) {
            return AnimatedEmptyState(
              icon: Icons.event_note_outlined,
              title: 'No lectures recorded',
              subtitle: 'Tap Take Attendance to record your first lecture.',
              actionLabel: 'Take Attendance',
              onAction: () {
                Navigator.of(context).push(
                  SharedAxisPageRoute(
                    builder: (_) => TakeAttendanceScreen(
                      sectionId: sectionId,
                      subject: subject,
                    ),
                  ),
                );
              },
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            itemCount: lectures.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final item = lectures[index];
              final lecture = item.lecture;

              final card = Dismissible(
                key: ValueKey('lecture_${lecture.id}'),
                direction: DismissDirection.endToStart,
                confirmDismiss: (_) async {
                  return await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Delete Lecture?'),
                          content: Text(
                            'Delete attendance for ${AppFormatters.displayIsoDate(lecture.date)} (${lecture.time})?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: theme.colorScheme.error,
                                foregroundColor: theme.colorScheme.onError,
                              ),
                              onPressed: () => Navigator.of(ctx).pop(true),
                              child: const Text('Delete'),
                            ),
                          ],
                        ),
                      ) ??
                      false;
                },
                onDismissed: (_) {
                  ref.read(databaseProvider).deleteLecture(lecture.id);
                },
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.error,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    Icons.delete_outline_rounded,
                    color: theme.colorScheme.onError,
                  ),
                ),
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      Navigator.of(context).push(
                        SharedAxisPageRoute(
                          builder: (_) => TakeAttendanceScreen(
                            sectionId: sectionId,
                            subject: subject,
                            existingLecture: lecture,
                          ),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${AppFormatters.displayIsoDate(lecture.date)} â€¢ ${lecture.time}',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (lecture.topic != null &&
                                    lecture.topic!.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    lecture.topic!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color:
                                          theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    _MiniPill(
                                      label: '${item.presentCount} P',
                                      color: AppColors.present,
                                    ),
                                    _MiniPill(
                                      label: '${item.absentCount} A',
                                      color: AppColors.absent,
                                    ),
                                    if (item.leaveCount > 0)
                                      _MiniPill(
                                        label: '${item.leaveCount} L',
                                        color: AppColors.leave,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'View Report',
                            onPressed: () {
                              Navigator.of(context).push(
                                SharedAxisPageRoute(
                                  builder: (_) => ReportDetailScreen.lecture(
                                    lectureId: lecture.id,
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.assessment_outlined),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );

              if (reduce || index >= 12) return card;
              return card
                  .animate()
                  .fadeIn(
                    duration: AppMotion.fast,
                    delay: Duration(milliseconds: 30 * index),
                  )
                  .slideY(
                    begin: 0.05,
                    end: 0,
                    duration: AppMotion.fast,
                    delay: Duration(milliseconds: 30 * index),
                    curve: AppMotion.ease,
                  );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'lectures_take_fab',
        onPressed: () {
          Navigator.of(context).push(
            SharedAxisPageRoute(
              builder: (_) => TakeAttendanceScreen(
                sectionId: sectionId,
                subject: subject,
              ),
            ),
          );
        },
        icon: const Icon(Icons.fact_check_outlined),
        label: const Text('Take Attendance'),
      ),
    );
  }
}

class _MiniPill extends StatelessWidget {
  const _MiniPill({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
