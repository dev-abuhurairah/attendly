import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:attendly/core/utils/motion.dart';
import 'package:attendly/data/db/app_database.dart';
import 'package:attendly/data/providers/database_provider.dart';
import 'package:attendly/features/attendance/ui/subject_lectures_screen.dart';
import 'package:attendly/features/attendance/ui/take_attendance_screen.dart';
import 'package:attendly/features/section/logic/section_providers.dart';
import 'package:attendly/widgets/animated_empty_state.dart';
import 'package:attendly/widgets/skeleton_shimmer.dart';

class SubjectsTab extends ConsumerWidget {
  const SubjectsTab({super.key, required this.sectionId});

  final int sectionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjectsAsync = ref.watch(subjectsBySectionProvider(sectionId));
    final reduce = AppMotion.reduceMotion(context);

    return Scaffold(
      body: subjectsAsync.when(
        loading: () => const SkeletonCardList(itemCount: 4, itemHeight: 110),
        error: (err, _) => Center(child: Text('Error loading subjects: $err')),
        data: (subjects) {
          if (subjects.isEmpty) {
            return AnimatedEmptyState(
              icon: Icons.menu_book_outlined,
              title: 'No subjects yet',
              subtitle:
                  'Add subjects taught to this section to start taking attendance.',
              actionLabel: 'Add Subject',
              onAction: () => _showSubjectFormSheet(context, ref),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            itemCount: subjects.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final subject = subjects[index];
              final card = _SubjectCard(
                subject: subject,
                onTakeAttendance: () {
                  Navigator.of(context).push(
                    SharedAxisPageRoute(
                      builder: (_) => TakeAttendanceScreen(
                        sectionId: sectionId,
                        subject: subject,
                      ),
                    ),
                  );
                },
                onOpenHistory: () {
                  Navigator.of(context).push(
                    SharedAxisPageRoute(
                      builder: (_) => SubjectLecturesScreen(
                        sectionId: sectionId,
                        subject: subject,
                      ),
                    ),
                  );
                },
                onEdit: () => _showSubjectFormSheet(
                  context,
                  ref,
                  editing: subject,
                ),
                onDelete: () => _confirmDelete(context, ref, subject),
              );

              if (reduce || index >= 12) return card;
              return card
                  .animate()
                  .fadeIn(
                    duration: AppMotion.standard,
                    delay: Duration(milliseconds: 35 * index),
                  )
                  .slideY(
                    begin: 0.05,
                    end: 0,
                    duration: AppMotion.standard,
                    delay: Duration(milliseconds: 35 * index),
                    curve: AppMotion.ease,
                  );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'subjects_add_fab',
        onPressed: () => _showSubjectFormSheet(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Subject'),
      ),
    );
  }

  Future<void> _showSubjectFormSheet(
    BuildContext context,
    WidgetRef ref, {
    Subject? editing,
  }) async {
    final nameController = TextEditingController(text: editing?.name ?? '');
    final creditController = TextEditingController(
      text: (editing?.creditHours ?? 3).toString(),
    );
    final totalController = TextEditingController(
      text: editing?.totalLectures?.toString() ?? '',
    );
    final formKey = GlobalKey<FormState>();

    await showAppBottomSheet<void>(
      context: context,
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  editing == null ? 'Add Subject' : 'Edit Subject',
                  style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: nameController,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Subject Name',
                    hintText: 'e.g. Data Structures',
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Enter subject name'
                      : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: creditController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Credit Hours',
                          hintText: '3',
                        ),
                        validator: (v) {
                          final n = int.tryParse(v?.trim() ?? '');
                          if (n == null || n < 1 || n > 12) {
                            return '1 - 12';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: totalController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Total Lectures (opt)',
                          hintText: 'e.g. 45',
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return null;
                          final n = int.tryParse(v.trim());
                          if (n == null || n < 1) return 'Invalid';
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;
                    final db = ref.read(databaseProvider);
                    final credits = int.parse(creditController.text.trim());
                    final total = int.tryParse(totalController.text.trim());

                    if (editing == null) {
                      await db.createSubject(
                        sectionId: sectionId,
                        name: nameController.text,
                        creditHours: credits,
                        totalLectures: total,
                      );
                    } else {
                      await db.updateSubject(
                        id: editing.id,
                        name: nameController.text,
                        creditHours: credits,
                        totalLectures: total,
                      );
                    }
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  child: Text(editing == null ? 'Create Subject' : 'Save'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Subject subject,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Subject?'),
        content: Text(
          'Delete "${subject.name}" and all recorded lectures for it?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(databaseProvider).deleteSubject(subject.id);
    }
  }
}

class _SubjectCard extends ConsumerWidget {
  const _SubjectCard({
    required this.subject,
    required this.onTakeAttendance,
    required this.onOpenHistory,
    required this.onEdit,
    required this.onDelete,
  });

  final Subject subject;
  final VoidCallback onTakeAttendance;
  final VoidCallback onOpenHistory;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final lectures =
        ref.watch(lecturesBySubjectProvider(subject.id)).value ?? const [];
    final conducted = lectures.length;
    final planned = subject.totalLectures;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpenHistory,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subject.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${subject.creditHours} Cr. Hrs â€¢ '
                          '${planned != null ? '$conducted / $planned lectures' : '$conducted ${conducted == 1 ? 'lecture' : 'lectures'}'}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: Icon(
                      Icons.more_vert_rounded,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    onSelected: (value) {
                      if (value == 'history') onOpenHistory();
                      if (value == 'edit') onEdit();
                      if (value == 'delete') onDelete();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'history',
                        child: Text('Past Lectures'),
                      ),
                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onTakeAttendance,
                      icon: const Icon(Icons.fact_check_outlined, size: 18),
                      label: const Text('Take Attendance'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: onOpenHistory,
                    icon: const Icon(Icons.history_rounded, size: 18),
                    label: const Text('History'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
