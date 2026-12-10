import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:attendly/core/utils/motion.dart';
import 'package:attendly/data/db/app_database.dart';
import 'package:attendly/data/models/report_models.dart';
import 'package:attendly/data/providers/database_provider.dart';
import 'package:attendly/features/home/logic/home_providers.dart';
import 'package:attendly/features/section/ui/section_screen.dart';
import 'package:attendly/features/settings/ui/settings_screen.dart';
import 'package:attendly/widgets/animated_empty_state.dart';
import 'package:attendly/widgets/skeleton_shimmer.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final activeSemester = ref.watch(activeSemesterProvider);
    final sectionsAsync = ref.watch(sectionsForActiveSemesterProvider);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(
          children: [
            Text(
              'Attendly',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(width: 12),
            if (activeSemester != null)
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _showSemesterSheet(context, ref),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer
                        .withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 140),
                        child: Text(
                          activeSemester.name,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onPrimaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: () {
              Navigator.of(context).push(
                SharedAxisPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
            icon: const Icon(Icons.tune_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: sectionsAsync.when(
        loading: () => const SkeletonCardList(itemCount: 4, itemHeight: 88),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not load sections: $err'),
          ),
        ),
        data: (sections) {
          if (sections.isEmpty) {
            return AnimatedEmptyState(
              icon: Icons.class_outlined,
              title: 'No sections yet',
              subtitle:
                  'Add a class section like BSCS-A to manage students, subjects, and attendance.',
              actionLabel: 'Add Section',
              onAction: () => _showSectionFormSheet(
                context,
                ref,
                semesterId: activeSemester?.id,
              ),
            );
          }

          final reduce = AppMotion.reduceMotion(context);
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            itemCount: sections.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final summary = sections[index];
              final card = _SectionCard(
                summary: summary,
                semesterName: activeSemester?.name ?? '',
                onTap: () {
                  Navigator.of(context).push(
                    SharedAxisPageRoute(
                      builder: (_) => SectionScreen(
                        sectionId: summary.section.id,
                        initialName: summary.section.name,
                        semesterName: activeSemester?.name ?? '',
                      ),
                    ),
                  );
                },
                onRename: () => _showSectionFormSheet(
                  context,
                  ref,
                  semesterId: activeSemester?.id,
                  editing: summary.section,
                ),
                onDelete: () => _confirmDeleteSection(
                  context,
                  ref,
                  summary.section,
                ),
              );

              if (reduce || index >= 12) return card;
              return card
                  .animate()
                  .fadeIn(
                    duration: AppMotion.standard,
                    delay: Duration(milliseconds: 35 * index),
                  )
                  .slideY(
                    begin: 0.06,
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
        heroTag: 'home_add_section_fab',
        onPressed: () => _showSectionFormSheet(
          context,
          ref,
          semesterId: activeSemester?.id,
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Section'),
      ),
    );
  }

  Future<void> _showSectionFormSheet(
    BuildContext context,
    WidgetRef ref, {
    required int? semesterId,
    Section? editing,
  }) async {
    if (semesterId == null) return;
    final controller = TextEditingController(text: editing?.name ?? '');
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
                  editing == null ? 'New Section' : 'Rename Section',
                  style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: controller,
                  autofocus: true,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Section Name',
                    hintText: 'e.g. BSCS-A',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Enter a section name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;
                    final home = ref.read(homeControllerProvider);
                    if (editing == null) {
                      await home.createSection(
                        semesterId: semesterId,
                        name: controller.text,
                      );
                    } else {
                      await home.renameSection(editing.id, controller.text);
                    }
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  child: Text(editing == null ? 'Create Section' : 'Save'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmDeleteSection(
    BuildContext context,
    WidgetRef ref,
    Section section,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Section?'),
        content: Text(
          'Deleting "${section.name}" will permanently remove all its students, subjects, and attendance records.',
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
      await ref.read(homeControllerProvider).deleteSection(section.id);
    }
  }

  Future<void> _showSemesterSheet(BuildContext context, WidgetRef ref) async {
    await showAppBottomSheet<void>(
      context: context,
      builder: (ctx) {
        return Consumer(
          builder: (ctx, ref, _) {
            final semesters =
                ref.watch(semestersStreamProvider).value ?? const <Semester>[];
            final activeId = ref.watch(activeSemesterIdProvider);
            final theme = Theme.of(ctx);

            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        'Semesters',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () => _showSemesterFormDialog(ctx, ref),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('New'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 320),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: semesters.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, index) {
                        final sem = semesters[index];
                        final isSelected = sem.id == activeId;
                        return ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: isSelected
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.outline,
                            ),
                          ),
                          tileColor: isSelected
                              ? theme.colorScheme.primaryContainer
                                  .withValues(alpha: 0.35)
                              : null,
                          title: Text(
                            sem.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          leading: Icon(
                            isSelected
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            color: isSelected
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                          onTap: () async {
                            await ref
                                .read(homeControllerProvider)
                                .selectSemester(sem.id);
                            if (ctx.mounted) Navigator.of(ctx).pop();
                          },
                          trailing: PopupMenuButton<String>(
                            onSelected: (value) async {
                              if (value == 'rename') {
                                await _showSemesterFormDialog(
                                  ctx,
                                  ref,
                                  editing: sem,
                                );
                              } else if (value == 'delete' &&
                                  semesters.length > 1) {
                                await ref
                                    .read(homeControllerProvider)
                                    .deleteSemester(sem.id);
                              }
                            },
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: 'rename',
                                child: Text('Rename'),
                              ),
                              if (semesters.length > 1)
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Delete'),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showSemesterFormDialog(
    BuildContext context,
    WidgetRef ref, {
    Semester? editing,
  }) async {
    final controller = TextEditingController(text: editing?.name ?? '');
    final formKey = GlobalKey<FormState>();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(editing == null ? 'New Semester' : 'Rename Semester'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Semester Name',
              hintText: 'e.g. Spring 2027',
            ),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Enter a semester name' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final home = ref.read(homeControllerProvider);
              if (editing == null) {
                await home.createSemester(controller.text);
              } else {
                await home.renameSemester(editing.id, controller.text);
              }
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.summary,
    required this.semesterName,
    required this.onTap,
    required this.onRename,
    required this.onDelete,
  });

  final SectionSummary summary;
  final String semesterName;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final section = summary.section;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 10, 18),
          child: Row(
            children: [
              Hero(
                tag: 'section_badge_${section.id}',
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    section.name.isNotEmpty
                        ? section.name.substring(0, section.name.length >= 2 ? 2 : 1).toUpperCase()
                        : 'S',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Hero(
                      tag: 'section_title_${section.id}',
                      child: Material(
                        color: Colors.transparent,
                        child: Text(
                          section.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${summary.studentCount} ${summary.studentCount == 1 ? 'student' : 'students'}'
                      ' â€¢ ${summary.subjectCount} ${summary.subjectCount == 1 ? 'subject' : 'subjects'}',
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
                  if (value == 'rename') onRename();
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'rename', child: Text('Rename')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
