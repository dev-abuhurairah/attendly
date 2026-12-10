import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:attendly/core/theme/app_theme.dart';
import 'package:attendly/core/utils/formatters.dart';
import 'package:attendly/core/utils/motion.dart';
import 'package:attendly/data/db/app_database.dart';
import 'package:attendly/data/models/report_models.dart';
import 'package:attendly/data/providers/database_provider.dart';
import 'package:attendly/features/section/logic/section_providers.dart';
import 'package:attendly/widgets/animated_checkmark_dialog.dart';
import 'package:attendly/widgets/animated_counter.dart';
import 'package:attendly/widgets/animated_empty_state.dart';
import 'package:attendly/widgets/skeleton_shimmer.dart';

class TakeAttendanceScreen extends ConsumerStatefulWidget {
  const TakeAttendanceScreen({
    super.key,
    required this.sectionId,
    required this.subject,
    this.existingLecture,
  });

  final int sectionId;
  final Subject subject;
  final Lecture? existingLecture;

  @override
  ConsumerState<TakeAttendanceScreen> createState() =>
      _TakeAttendanceScreenState();
}

class _TakeAttendanceScreenState extends ConsumerState<TakeAttendanceScreen> {
  late int _selectedSubjectId;
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  late final TextEditingController _topicController;

  List<Student> _students = const [];
  final Map<int, AttendanceStatus> _statuses = {};
  bool _loading = true;
  bool _saving = false;
  bool _isDirty = false;
  String? _loadError;

  bool get _isEditing => widget.existingLecture != null;

  @override
  void initState() {
    super.initState();
    _selectedSubjectId = widget.subject.id;
    final existing = widget.existingLecture;
    if (existing != null) {
      _selectedDate = DateTime.tryParse(existing.date) ?? DateTime.now();
      _selectedTime = _parseTime(existing.time);
      _topicController = TextEditingController(text: existing.topic ?? '');
    } else {
      _selectedDate = DateTime.now();
      _selectedTime = TimeOfDay.now();
      _topicController = TextEditingController();
    }
    _topicController.addListener(() {
      if (!_isDirty && mounted) {
        setState(() => _isDirty = true);
      }
    });
    _loadInitialData();
  }

  @override
  void dispose() {
    _topicController.dispose();
    super.dispose();
  }

  TimeOfDay _parseTime(String raw) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})\s*(AM|PM)?$', caseSensitive: false)
        .firstMatch(raw.trim());
    if (match == null) return TimeOfDay.now();
    var hour = int.tryParse(match.group(1)!) ?? 9;
    final minute = int.tryParse(match.group(2)!) ?? 0;
    final period = match.group(3)?.toUpperCase();
    if (period == 'PM' && hour < 12) hour += 12;
    if (period == 'AM' && hour == 12) hour = 0;
    return TimeOfDay(hour: hour.clamp(0, 23), minute: minute.clamp(0, 59));
  }

  Future<void> _loadInitialData() async {
    try {
      final db = ref.read(databaseProvider);
      final students = await db.getStudentsForSection(widget.sectionId);
      Map<int, AttendanceStatus> existingMap = {};
      if (widget.existingLecture != null) {
        existingMap =
            await db.getAttendanceMapForLecture(widget.existingLecture!.id);
      }

      if (!mounted) return;
      setState(() {
        _students = students;
        for (final s in students) {
          _statuses[s.id] = existingMap[s.id] ?? AttendanceStatus.present;
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.toString();
        _loading = false;
      });
    }
  }

  void _cycleStatus(int studentId) {
    HapticFeedback.lightImpact();
    setState(() {
      final current = _statuses[studentId] ?? AttendanceStatus.present;
      _statuses[studentId] = current.next();
      _isDirty = true;
    });
  }

  void _markAllPresent() {
    HapticFeedback.lightImpact();
    setState(() {
      for (final s in _students) {
        _statuses[s.id] = AttendanceStatus.present;
      }
      _isDirty = true;
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = picked;
        _isDirty = true;
      });
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedTime = picked;
        _isDirty = true;
      });
    }
  }

  Future<void> _save() async {
    if (_students.isEmpty || _saving) return;
    setState(() => _saving = true);

    try {
      final db = ref.read(databaseProvider);
      final isoDate = AppFormatters.isoDate(_selectedDate);
      final timeText = AppFormatters.formatTimeOfDay(_selectedTime);

      if (_isEditing) {
        await db.updateLectureAttendance(
          lectureId: widget.existingLecture!.id,
          date: isoDate,
          time: timeText,
          topic: _topicController.text,
          statuses: _statuses,
        );
      } else {
        await db.saveNewLectureAttendance(
          subjectId: _selectedSubjectId,
          date: isoDate,
          time: timeText,
          topic: _topicController.text,
          statuses: _statuses,
        );
      }

      if (!mounted) return;
      setState(() {
        _saving = false;
        _isDirty = false;
      });

      await AnimatedCheckmarkDialog.show(
        context,
        message: _isEditing ? 'Attendance Updated' : 'Attendance Saved',
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save: $e')),
      );
    }
  }

  Future<bool> _confirmDiscard() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unsaved Changes'),
        content: const Text(
          'You have unsaved attendance changes. Discard and leave?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Editing'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subjects =
        ref.watch(subjectsBySectionProvider(widget.sectionId)).value ??
            [widget.subject];

    var presentCount = 0;
    var absentCount = 0;
    var leaveCount = 0;
    for (final s in _students) {
      switch (_statuses[s.id] ?? AttendanceStatus.present) {
        case AttendanceStatus.present:
          presentCount++;
        case AttendanceStatus.absent:
          absentCount++;
        case AttendanceStatus.leave:
          leaveCount++;
      }
    }

    return PopScope(
      canPop: !_isDirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await _confirmDiscard();
        if (discard && context.mounted) {
          setState(() => _isDirty = false);
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isEditing ? 'Edit Attendance' : 'Take Attendance'),
        ),
        body: _loading
            ? const SkeletonCardList(itemCount: 7, itemHeight: 68)
            : _loadError != null
                ? Center(child: Text('Error: $_loadError'))
                : _students.isEmpty
                    ? const AnimatedEmptyState(
                        icon: Icons.people_outline_rounded,
                        title: 'No students in section',
                        subtitle:
                            'Add students in the Students tab before taking attendance.',
                      )
                    : Column(
                        children: [
                          // Lecture metadata card
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  children: [
                                    if (!_isEditing && subjects.length > 1) ...[
                                      DropdownButtonFormField<int>(
                                        initialValue: subjects.any(
                                                (s) => s.id == _selectedSubjectId)
                                            ? _selectedSubjectId
                                            : subjects.first.id,
                                        decoration: const InputDecoration(
                                          labelText: 'Subject',
                                          isDense: true,
                                        ),
                                        items: subjects
                                            .map(
                                              (s) => DropdownMenuItem<int>(
                                                value: s.id,
                                                child: Text(s.name),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: (val) {
                                          if (val != null) {
                                            setState(() {
                                              _selectedSubjectId = val;
                                              _isDirty = true;
                                            });
                                          }
                                        },
                                      ),
                                      const SizedBox(height: 10),
                                    ] else
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          widget.subject.name,
                                          style: theme.textTheme.titleMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    if (_isEditing || subjects.length <= 1)
                                      const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: _pickDate,
                                            icon: const Icon(
                                              Icons.calendar_today_rounded,
                                              size: 16,
                                            ),
                                            label: Text(
                                              AppFormatters.displayDate(
                                                _selectedDate,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: _pickTime,
                                            icon: const Icon(
                                              Icons.schedule_rounded,
                                              size: 16,
                                            ),
                                            label: Text(
                                              AppFormatters.formatTimeOfDay(
                                                _selectedTime,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    TextField(
                                      controller: _topicController,
                                      decoration: const InputDecoration(
                                        hintText: 'Lecture topic (optional)',
                                        isDense: true,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          // Live counter + Mark all present bar
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                            child: Row(
                              children: [
                                _CountBadge(
                                  count: presentCount,
                                  label: 'present',
                                  color: AppColors.present,
                                ),
                                const SizedBox(width: 8),
                                _CountBadge(
                                  count: absentCount,
                                  label: 'absent',
                                  color: AppColors.absent,
                                ),
                                if (leaveCount > 0) ...[
                                  const SizedBox(width: 8),
                                  _CountBadge(
                                    count: leaveCount,
                                    label: 'leave',
                                    color: AppColors.leave,
                                  ),
                                ],
                                const Spacer(),
                                TextButton(
                                  onPressed: _markAllPresent,
                                  child: const Text('Mark all present'),
                                ),
                              ],
                            ),
                          ),

                          // Virtualized student list (smooth for 500+ students)
                          Expanded(
                            child: ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                              itemCount: _students.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, index) {
                                final student = _students[index];
                                final status = _statuses[student.id] ??
                                    AttendanceStatus.present;
                                return _StudentAttendanceTile(
                                  key: ValueKey('att_${student.id}'),
                                  student: student,
                                  status: status,
                                  onTap: () => _cycleStatus(student.id),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
        bottomNavigationBar: _students.isEmpty || _loading
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: ElevatedButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            _isEditing ? 'Update Attendance' : 'Save Attendance',
                          ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({
    required this.count,
    required this.label,
    required this.color,
  });

  final int count;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedIntCounter(
            value: count,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w500,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _StudentAttendanceTile extends StatefulWidget {
  const _StudentAttendanceTile({
    super.key,
    required this.student,
    required this.status,
    required this.onTap,
  });

  final Student student;
  final AttendanceStatus status;
  final VoidCallback onTap;

  @override
  State<_StudentAttendanceTile> createState() => _StudentAttendanceTileState();
}

class _StudentAttendanceTileState extends State<_StudentAttendanceTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounceController;
  late final Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _scaleAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.965), weight: 45),
      TweenSequenceItem(tween: Tween(begin: 0.965, end: 1.0), weight: 55),
    ]).animate(CurvedAnimation(
      parent: _bounceController,
      curve: Curves.easeOutCubic,
    ));
  }

  @override
  void dispose() {
    _bounceController.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (!AppMotion.reduceMotion(context)) {
      _bounceController.forward(from: 0);
    }
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final duration = AppMotion.duration(context, AppMotion.fast);

    final (color, softColor) = switch (widget.status) {
      AttendanceStatus.present => (
          AppColors.present,
          isDark ? AppColors.presentSoftDark : AppColors.presentSoftLight,
        ),
      AttendanceStatus.absent => (
          AppColors.absent,
          isDark ? AppColors.absentSoftDark : AppColors.absentSoftLight,
        ),
      AttendanceStatus.leave => (
          AppColors.leave,
          isDark ? AppColors.leaveSoftDark : AppColors.leaveSoftLight,
        ),
    };

    return ScaleTransition(
      scale: _scaleAnim,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _handleTap,
          child: AnimatedContainer(
            duration: duration,
            curve: AppMotion.ease,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: color.withValues(alpha: 0.45),
                width: 1.4,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.student.name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.student.rollNo,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedContainer(
                  duration: duration,
                  curve: AppMotion.ease,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: softColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    widget.status.label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
