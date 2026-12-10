import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:attendly/core/theme/app_theme.dart';
import 'package:attendly/core/utils/formatters.dart';
import 'package:attendly/core/utils/motion.dart';
import 'package:attendly/data/models/report_models.dart';
import 'package:attendly/data/providers/database_provider.dart';
import 'package:attendly/features/reports/logic/report_export_service.dart';
import 'package:attendly/features/reports/ui/attendance_charts.dart';
import 'package:attendly/widgets/animated_empty_state.dart';
import 'package:attendly/widgets/skeleton_shimmer.dart';

enum ReportKind { lecture, subject, semester }

class ReportDetailScreen extends ConsumerStatefulWidget {
  const ReportDetailScreen._({
    required this.kind,
    this.lectureId,
    this.subjectId,
    this.sectionId,
  });

  factory ReportDetailScreen.lecture({required int lectureId}) =>
      ReportDetailScreen._(kind: ReportKind.lecture, lectureId: lectureId);

  factory ReportDetailScreen.subject({required int subjectId}) =>
      ReportDetailScreen._(kind: ReportKind.subject, subjectId: subjectId);

  factory ReportDetailScreen.semester({required int sectionId}) =>
      ReportDetailScreen._(kind: ReportKind.semester, sectionId: sectionId);

  final ReportKind kind;
  final int? lectureId;
  final int? subjectId;
  final int? sectionId;

  @override
  ConsumerState<ReportDetailScreen> createState() => _ReportDetailScreenState();
}

class _ReportDetailScreenState extends ConsumerState<ReportDetailScreen> {
  final GlobalKey _pngBoundaryKey = GlobalKey();
  bool _exporting = false;

  LectureReportData? _lectureData;
  SubjectReportData? _subjectData;
  SemesterReportData? _semesterData;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final db = ref.read(databaseProvider);
      switch (widget.kind) {
        case ReportKind.lecture:
          _lectureData = await db.getLectureReport(widget.lectureId!);
        case ReportKind.subject:
          _subjectData = await db.getSubjectReport(widget.subjectId!);
        case ReportKind.semester:
          _semesterData =
              await db.getSemesterSectionReport(widget.sectionId!);
      }
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  String get _title => switch (widget.kind) {
        ReportKind.lecture => 'Lecture Report',
        ReportKind.subject => 'Subject Report',
        ReportKind.semester => 'Semester Report',
      };

  @override
  Widget build(BuildContext context) {
    final threshold = ref.watch(thresholdProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(_title),
        actions: [
          if (!_loading && _error == null && _hasData)
            IconButton(
              tooltip: 'Export & Share',
              onPressed: _exporting ? null : () => _showExportSheet(threshold),
              icon: _exporting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.ios_share_rounded),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: _loading
          ? const SkeletonCardList(itemCount: 5, itemHeight: 96)
          : _error != null
              ? Center(child: Text('Failed to load report: $_error'))
              : !_hasData
                  ? const AnimatedEmptyState(
                      icon: Icons.assessment_outlined,
                      title: 'Report unavailable',
                      subtitle: 'No attendance data found for this report.',
                    )
                  : _buildBody(context, threshold),
    );
  }

  bool get _hasData => switch (widget.kind) {
        ReportKind.lecture => _lectureData != null,
        ReportKind.subject => _subjectData != null,
        ReportKind.semester => _semesterData != null,
      };

  Widget _buildBody(BuildContext context, double threshold) {
    switch (widget.kind) {
      case ReportKind.lecture:
        return _buildLectureBody(context, _lectureData!);
      case ReportKind.subject:
        return _buildSubjectBody(context, _subjectData!, threshold);
      case ReportKind.semester:
        return _buildSemesterBody(context, _semesterData!, threshold);
    }
  }

  Widget _buildLectureBody(BuildContext context, LectureReportData data) {
    final theme = Theme.of(context);
    final total = data.rows.length;
    final pct = AppFormatters.percentage(data.presentCount, total);
    final captureAllRows = data.rows.length <= 80;

    final headerAndCharts = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ReportHeaderCard(
          title: data.subject.name,
          subtitle:
              '${data.section.name} â€¢ ${AppFormatters.displayIsoDate(data.lecture.date)} â€¢ ${data.lecture.time}',
          extra: data.lecture.topic,
        ),
        const SizedBox(height: 12),
        AttendanceDonutCard(
          present: data.presentCount,
          absent: data.absentCount,
          leave: data.leaveCount,
          overallPercentage: pct,
        ),
        const SizedBox(height: 16),
      ],
    );

    if (captureAllRows) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: RepaintBoundary(
          key: _pngBoundaryKey,
          child: Container(
            color: theme.scaffoldBackgroundColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                headerAndCharts,
                for (final row in data.rows) ...[
                  _LectureRowTile(row: row),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          sliver: SliverToBoxAdapter(
            child: RepaintBoundary(
              key: _pngBoundaryKey,
              child: Container(
                color: theme.scaffoldBackgroundColor,
                child: headerAndCharts,
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          sliver: SliverList.separated(
            itemCount: data.rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, i) => _LectureRowTile(row: data.rows[i]),
          ),
        ),
      ],
    );
  }

  Widget _buildSubjectBody(
    BuildContext context,
    SubjectReportData data,
    double threshold,
  ) {
    final theme = Theme.of(context);
    final captureAllRows = data.rows.length <= 80;

    final summaryBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ReportHeaderCard(
          title: data.subject.name,
          subtitle:
              '${data.section.name} â€¢ ${data.subject.creditHours} Cr. Hrs â€¢ ${data.totalLectures} Lectures',
          extra: 'Threshold: ${threshold.toStringAsFixed(0)}%',
        ),
        const SizedBox(height: 12),
        AttendanceDonutCard(
          present: data.totalPresent,
          absent: data.totalAbsent,
          leave: data.totalLeave,
          overallPercentage: data.overallPercentage,
        ),
        if (data.trend.isNotEmpty) ...[
          const SizedBox(height: 12),
          AttendanceBarCard(
            title: 'Lecture-by-Lecture Attendance',
            threshold: threshold,
            points: data.trend
                .map(
                  (t) => BarChartPoint(
                    label: shortDateLabel(t.lecture.date),
                    percentage: t.attendanceRate,
                  ),
                )
                .toList(),
          ),
        ],
        const SizedBox(height: 16),
        Text(
          'Students (${data.rows.length})',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
      ],
    );

    if (captureAllRows) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: RepaintBoundary(
          key: _pngBoundaryKey,
          child: Container(
            color: theme.scaffoldBackgroundColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                summaryBlock,
                for (final row in data.rows) ...[
                  _StudentStatsTile(stats: row, threshold: threshold),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          sliver: SliverToBoxAdapter(
            child: RepaintBoundary(
              key: _pngBoundaryKey,
              child: Container(
                color: theme.scaffoldBackgroundColor,
                child: summaryBlock,
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          sliver: SliverList.separated(
            itemCount: data.rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, i) => _StudentStatsTile(
              stats: data.rows[i],
              threshold: threshold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSemesterBody(
    BuildContext context,
    SemesterReportData data,
    double threshold,
  ) {
    final theme = Theme.of(context);
    final captureAllRows = data.rows.length <= 80;

    final summaryBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ReportHeaderCard(
          title: '${data.section.name} â€” Full Semester',
          subtitle:
              '${data.semester.name} â€¢ ${data.subjectBreakdowns.length} Subjects â€¢ ${data.totalLectures} Lectures',
          extra: 'Threshold: ${threshold.toStringAsFixed(0)}%',
        ),
        const SizedBox(height: 12),
        AttendanceDonutCard(
          present: data.totalPresent,
          absent: data.totalAbsent,
          leave: data.totalLeave,
          overallPercentage: data.overallPercentage,
        ),
        if (data.subjectBreakdowns.isNotEmpty) ...[
          const SizedBox(height: 12),
          AttendanceBarCard(
            title: 'Attendance by Subject',
            threshold: threshold,
            points: data.subjectBreakdowns
                .map(
                  (b) => BarChartPoint(
                    label: shortSubjectLabel(b.subject.name),
                    percentage: b.rate,
                  ),
                )
                .toList(),
          ),
        ],
        const SizedBox(height: 16),
        Text(
          'Student Standing (${data.rows.length})',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
      ],
    );

    if (captureAllRows) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: RepaintBoundary(
          key: _pngBoundaryKey,
          child: Container(
            color: theme.scaffoldBackgroundColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                summaryBlock,
                for (final row in data.rows) ...[
                  _StudentStatsTile(stats: row, threshold: threshold),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          sliver: SliverToBoxAdapter(
            child: RepaintBoundary(
              key: _pngBoundaryKey,
              child: Container(
                color: theme.scaffoldBackgroundColor,
                child: summaryBlock,
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          sliver: SliverList.separated(
            itemCount: data.rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, i) => _StudentStatsTile(
              stats: data.rows[i],
              threshold: threshold,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showExportSheet(double threshold) async {
    await showAppBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Export & Share Report',
              style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: const Text('Share as PDF'),
              subtitle: const Text('Formatted table with header & page numbers'),
              onTap: () {
                Navigator.of(ctx).pop();
                _exportPdf(threshold, printOnly: false);
              },
            ),
            ListTile(
              leading: const Icon(Icons.print_outlined),
              title: const Text('Preview / Print PDF'),
              onTap: () {
                Navigator.of(ctx).pop();
                _exportPdf(threshold, printOnly: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.table_chart_outlined),
              title: const Text('Share as Excel (.xlsx)'),
              onTap: () {
                Navigator.of(ctx).pop();
                _exportExcel(threshold);
              },
            ),
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('Share as PNG Image'),
              onTap: () {
                Navigator.of(ctx).pop();
                _exportPng();
              },
            ),
          ],
        ),
      ),
    );
  }

  String _baseFileName() {
    switch (widget.kind) {
      case ReportKind.lecture:
        final d = _lectureData!;
        return AppFormatters.sanitizeFileName(
          '${d.section.name}_${d.subject.name}_${d.lecture.date}',
        );
      case ReportKind.subject:
        final d = _subjectData!;
        return AppFormatters.sanitizeFileName(
          '${d.section.name}_${d.subject.name}_report',
        );
      case ReportKind.semester:
        final d = _semesterData!;
        return AppFormatters.sanitizeFileName(
          '${d.section.name}_${d.semester.name}_semester_report',
        );
    }
  }

  Future<void> _exportPdf(double threshold, {required bool printOnly}) async {
    setState(() => _exporting = true);
    try {
      final bytes = switch (widget.kind) {
        ReportKind.lecture =>
          await ReportExportService.buildLecturePdf(_lectureData!),
        ReportKind.subject => await ReportExportService.buildSubjectPdf(
            _subjectData!,
            threshold: threshold,
          ),
        ReportKind.semester => await ReportExportService.buildSemesterPdf(
            _semesterData!,
            threshold: threshold,
          ),
      };
      final name = '${_baseFileName()}.pdf';
      if (printOnly) {
        await ReportExportService.printPdf(bytes, name);
      } else {
        await ReportExportService.shareBytes(
          bytes: bytes,
          fileName: name,
          subject: _title,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF export failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportExcel(double threshold) async {
    setState(() => _exporting = true);
    try {
      final bytes = switch (widget.kind) {
        ReportKind.lecture =>
          ReportExportService.buildLectureExcel(_lectureData!),
        ReportKind.subject => ReportExportService.buildStatsExcel(
            title: 'Subject Semester Report',
            sectionName: _subjectData!.section.name,
            scopeLabel: _subjectData!.subject.name,
            threshold: threshold,
            rows: _subjectData!.rows,
          ),
        ReportKind.semester => ReportExportService.buildStatsExcel(
            title: 'Full Semester Report',
            sectionName: _semesterData!.section.name,
            scopeLabel: '${_semesterData!.semester.name} (All Subjects)',
            threshold: threshold,
            rows: _semesterData!.rows,
          ),
      };
      await ReportExportService.shareBytes(
        bytes: bytes,
        fileName: '${_baseFileName()}.xlsx',
        subject: _title,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Excel export failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportPng() async {
    setState(() => _exporting = true);
    try {
      final bytes =
          await ReportExportService.captureWidgetToPng(_pngBoundaryKey);
      await ReportExportService.shareBytes(
        bytes: bytes,
        fileName: '${_baseFileName()}.png',
        subject: _title,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PNG export failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }
}

class _ReportHeaderCard extends StatelessWidget {
  const _ReportHeaderCard({
    required this.title,
    required this.subtitle,
    this.extra,
  });

  final String title;
  final String subtitle;
  final String? extra;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (extra != null && extra!.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                extra!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LectureRowTile extends StatelessWidget {
  const _LectureRowTile({required this.row});

  final LectureReportRow row;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = switch (row.status) {
      AttendanceStatus.present => AppColors.present,
      AttendanceStatus.absent => AppColors.absent,
      AttendanceStatus.leave => AppColors.leave,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.student.name,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    row.student.rollNo,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                row.status.label,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StudentStatsTile extends StatelessWidget {
  const _StudentStatsTile({
    required this.stats,
    required this.threshold,
  });

  final StudentAttendanceStats stats;
  final double threshold;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLow = stats.totalLectures > 0 && stats.percentage < threshold;
    final accentColor = isLow ? AppColors.absent : theme.colorScheme.primary;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isLow
              ? AppColors.absent.withValues(alpha: 0.55)
              : theme.colorScheme.outline,
        ),
      ),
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
                        stats.student.name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: isLow ? AppColors.absent : null,
                        ),
                      ),
                      Text(
                        '${stats.student.rollNo} â€¢ P ${stats.present}  A ${stats.absent}  L ${stats.leave}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  AppFormatters.formatPercent(stats.percentage),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            AnimatedAttendanceProgressBar(
              percentage: stats.percentage,
              isBelowThreshold: isLow,
            ),
          ],
        ),
      ),
    );
  }
}
