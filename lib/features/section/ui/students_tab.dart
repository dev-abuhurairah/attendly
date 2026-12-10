import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:attendly/core/utils/import_parser.dart';
import 'package:attendly/core/utils/motion.dart';
import 'package:attendly/data/db/app_database.dart';
import 'package:attendly/data/providers/database_provider.dart';
import 'package:attendly/features/section/logic/section_providers.dart';
import 'package:attendly/widgets/animated_empty_state.dart';
import 'package:attendly/widgets/expandable_fab.dart';
import 'package:attendly/widgets/skeleton_shimmer.dart';

class StudentsTab extends ConsumerStatefulWidget {
  const StudentsTab({super.key, required this.sectionId});

  final int sectionId;

  @override
  ConsumerState<StudentsTab> createState() => _StudentsTabState();
}

class _StudentsTabState extends ConsumerState<StudentsTab> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final studentsAsync = ref.watch(studentsBySectionProvider(widget.sectionId));

    return Scaffold(
      body: studentsAsync.when(
        loading: () => const SkeletonCardList(itemCount: 6, itemHeight: 68),
        error: (err, _) => Center(child: Text('Error loading students: $err')),
        data: (students) {
          if (students.isEmpty) {
            return AnimatedEmptyState(
              icon: Icons.people_outline_rounded,
              title: 'No students added',
              subtitle:
                  'Add students one by one or import a CSV / Excel roster.',
              actionLabel: 'Add Student',
              onAction: () => _showStudentFormSheet(context),
            );
          }

          final q = _query.trim().toLowerCase();
          final filtered = q.isEmpty
              ? students
              : students
                  .where(
                    (s) =>
                        s.rollNo.toLowerCase().contains(q) ||
                        s.name.toLowerCase().contains(q),
                  )
                  .toList();

          final reduce = AppMotion.reduceMotion(context);

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Search roll no or name (${students.length})',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
                  ),
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'No matching students',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final student = filtered[index];
                          final row = Dismissible(
                            key: ValueKey('student_${student.id}'),
                            direction: DismissDirection.endToStart,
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
                            onDismissed: (_) => _deleteWithUndo(student),
                            child: Card(
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 4,
                                ),
                                leading: CircleAvatar(
                                  backgroundColor: theme
                                      .colorScheme.primaryContainer
                                      .withValues(alpha: 0.7),
                                  foregroundColor:
                                      theme.colorScheme.onPrimaryContainer,
                                  child: Text(
                                    student.name.isNotEmpty
                                        ? student.name[0].toUpperCase()
                                        : '?',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  student.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(student.rollNo),
                                trailing: Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                                onTap: () => _showStudentFormSheet(
                                  context,
                                  editing: student,
                                ),
                              ),
                            ),
                          );

                          if (reduce || index >= 12) return row;
                          return row
                              .animate()
                              .fadeIn(
                                duration: AppMotion.fast,
                                delay: Duration(milliseconds: 25 * index),
                              )
                              .slideX(
                                begin: 0.04,
                                end: 0,
                                duration: AppMotion.fast,
                                delay: Duration(milliseconds: 25 * index),
                                curve: AppMotion.ease,
                              );
                        },
                      ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: ExpandableFab(
        actions: [
          FabActionItem(
            label: 'Import Excel / CSV',
            icon: Icons.upload_file_rounded,
            onTap: _importStudents,
          ),
          FabActionItem(
            label: 'Add Student',
            icon: Icons.person_add_alt_1_rounded,
            onTap: () => _showStudentFormSheet(context),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteWithUndo(Student student) async {
    final db = ref.read(databaseProvider);
    await db.deleteStudent(student.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Removed ${student.name}'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              db.restoreStudent(student);
            },
          ),
        ),
      );
  }

  Future<void> _showStudentFormSheet(
    BuildContext context, {
    Student? editing,
  }) async {
    final rollController = TextEditingController(text: editing?.rollNo ?? '');
    final nameController = TextEditingController(text: editing?.name ?? '');
    final formKey = GlobalKey<FormState>();
    String? rollError;

    await showAppBottomSheet<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      editing == null ? 'Add Student' : 'Edit Student',
                      style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: rollController,
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: 'Roll No',
                        hintText: 'e.g. 2026-CS-01',
                        errorText: rollError,
                      ),
                      onChanged: (_) {
                        if (rollError != null) {
                          setSheetState(() => rollError = null);
                        }
                      },
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Enter roll number'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: nameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Student Name',
                        hintText: 'e.g. Ayesha Khan',
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Enter student name'
                          : null,
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;
                        final db = ref.read(databaseProvider);
                        final taken = await db.isRollNoTaken(
                          sectionId: widget.sectionId,
                          rollNo: rollController.text,
                          excludeStudentId: editing?.id,
                        );
                        if (taken) {
                          setSheetState(() {
                            rollError = 'Roll no already exists in this section';
                          });
                          return;
                        }
                        if (editing == null) {
                          await db.createStudent(
                            sectionId: widget.sectionId,
                            rollNo: rollController.text,
                            name: nameController.text,
                          );
                        } else {
                          await db.updateStudent(
                            id: editing.id,
                            rollNo: rollController.text,
                            name: nameController.text,
                          );
                        }
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                      child: Text(editing == null ? 'Add Student' : 'Save'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _importStudents() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'xlsx', 'xls'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;

      final file = result.files.first;
      final bytes = file.bytes ??
          (file.path != null ? await File(file.path!).readAsBytes() : null);
      if (bytes == null) {
        throw StateError('Unable to read selected file.');
      }

      final ext = file.extension ??
          (file.name.contains('.') ? file.name.split('.').last : 'csv');
      final parsed = StudentImportParser.parseBytes(
        bytes: bytes,
        extension: ext,
      );

      if (parsed.rows.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No valid rows found. Use columns: Roll No, Name.',
            ),
          ),
        );
        return;
      }

      final db = ref.read(databaseProvider);
      final outcome = await db.insertStudentsBulk(
        sectionId: widget.sectionId,
        entries: parsed.rows
            .map((r) => (rollNo: r.rollNo, name: r.name))
            .toList(),
      );

      if (!mounted) return;
      final skippedTotal = outcome.duplicateCount + parsed.skippedCount;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Imported ${outcome.insertedCount} students'
            '${skippedTotal > 0 ? ' ($skippedTotal skipped/duplicates)' : ''}.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Import failed: $e')),
      );
    }
  }
}
