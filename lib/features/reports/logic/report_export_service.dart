import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:excel/excel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import 'package:attendly/core/utils/formatters.dart';
import 'package:attendly/data/models/report_models.dart';

class ReportExportService {
  ReportExportService._();

  // ---------------------------------------------------------------------------
  // PDF Generation
  // ---------------------------------------------------------------------------

  static Future<Uint8List> buildLecturePdf(LectureReportData data) async {
    final doc = pw.Document();
    final dateLabel =
        '${AppFormatters.displayIsoDate(data.lecture.date)} • ${data.lecture.time}';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (ctx) => _pdfHeader(
          title: 'Lecture Attendance Report',
          section: data.section.name,
          subject: data.subject.name,
          date: dateLabel,
          subtitle: data.lecture.topic,
        ),
        footer: _pdfFooter,
        build: (ctx) => [
          pw.SizedBox(height: 12),
          _pdfSummaryStrip([
            'Total: ${data.rows.length}',
            'Present: ${data.presentCount}',
            'Absent: ${data.absentCount}',
            'Leave: ${data.leaveCount}',
          ]),
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            context: ctx,
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.6),
            headerDecoration:
                const pw.BoxDecoration(color: PdfColor.fromInt(0xFF0F766E)),
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontWeight: pw.FontWeight.bold,
              fontSize: 10,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9.5),
            cellPadding:
                const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            headers: const ['#', 'Roll No', 'Student Name', 'Status'],
            data: List.generate(data.rows.length, (i) {
              final r = data.rows[i];
              return [
                '${i + 1}',
                r.student.rollNo,
                r.student.name,
                r.status.label,
              ];
            }),
          ),
        ],
      ),
    );
    return doc.save();
  }

  static Future<Uint8List> buildSubjectPdf(
    SubjectReportData data, {
    required double threshold,
  }) async {
    final doc = pw.Document();
    final generatedDate = AppFormatters.displayDate(DateTime.now());

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (ctx) => _pdfHeader(
          title: 'Subject Semester Report',
          section: data.section.name,
          subject:
              '${data.subject.name} (${data.subject.creditHours} Cr. Hrs)',
          date: 'Generated $generatedDate',
          subtitle:
              'Lectures: ${data.totalLectures} • Minimum Threshold: ${threshold.toStringAsFixed(0)}%',
        ),
        footer: _pdfFooter,
        build: (ctx) => [
          pw.SizedBox(height: 12),
          _pdfSummaryStrip([
            'Students: ${data.rows.length}',
            'Lectures: ${data.totalLectures}',
            'Class Avg: ${AppFormatters.formatPercent(data.overallPercentage)}',
            'Below ${threshold.toStringAsFixed(0)}%: ${data.rows.where((r) => r.totalLectures > 0 && r.percentage < threshold).length}',
          ]),
          pw.SizedBox(height: 14),
          _buildStatsTable(data.rows, threshold: threshold),
        ],
      ),
    );
    return doc.save();
  }

  static Future<Uint8List> buildSemesterPdf(
    SemesterReportData data, {
    required double threshold,
  }) async {
    final doc = pw.Document();
    final generatedDate = AppFormatters.displayDate(DateTime.now());

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (ctx) => _pdfHeader(
          title: 'Full Semester Attendance Report',
          section: '${data.section.name} • ${data.semester.name}',
          subject: 'All Subjects Combined (${data.subjectBreakdowns.length})',
          date: 'Generated $generatedDate',
          subtitle:
              'Total Lectures: ${data.totalLectures} • Minimum Threshold: ${threshold.toStringAsFixed(0)}%',
        ),
        footer: _pdfFooter,
        build: (ctx) => [
          pw.SizedBox(height: 12),
          _pdfSummaryStrip([
            'Students: ${data.rows.length}',
            'Subjects: ${data.subjectBreakdowns.length}',
            'Lectures: ${data.totalLectures}',
            'Overall Avg: ${AppFormatters.formatPercent(data.overallPercentage)}',
          ]),
          pw.SizedBox(height: 14),
          if (data.subjectBreakdowns.isNotEmpty) ...[
            pw.Text(
              'Subject Summary',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              context: ctx,
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              headerDecoration:
                  const pw.BoxDecoration(color: PdfColors.blueGrey700),
              headerStyle: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
                fontSize: 9.5,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headers: const [
                'Subject',
                'Lectures',
                'Present',
                'Absent',
                'Leave',
                'Rate',
              ],
              data: data.subjectBreakdowns
                  .map((b) => [
                        b.subject.name,
                        '${b.lectureCount}',
                        '${b.presentCount}',
                        '${b.absentCount}',
                        '${b.leaveCount}',
                        AppFormatters.formatPercent(b.rate),
                      ])
                  .toList(),
            ),
            pw.SizedBox(height: 16),
          ],
          pw.Text(
            'Student Cumulative Standing',
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 6),
          _buildStatsTable(data.rows, threshold: threshold),
        ],
      ),
    );
    return doc.save();
  }

  static pw.Widget _pdfHeader({
    required String title,
    required String section,
    required String subject,
    required String date,
    String? subtitle,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 10),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColor.fromInt(0xFF0F766E), width: 1.5),
        ),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  title,
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                    color: const PdfColor.fromInt(0xFF0F766E),
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  'Section: $section   |   Subject: $subject',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                if (subtitle != null && subtitle.trim().isNotEmpty) ...[
                  pw.SizedBox(height: 2),
                  pw.Text(
                    subtitle,
                    style: const pw.TextStyle(
                      fontSize: 9,
                      color: PdfColors.grey700,
                    ),
                  ),
                ],
              ],
            ),
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'Attendly',
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey700,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                date,
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _pdfFooter(pw.Context context) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: PdfColors.grey300, width: 0.5),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Generated offline by Attendly',
            style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey600),
          ),
          pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey600),
          ),
        ],
      ),
    );
  }

  static pw.Widget _pdfSummaryStrip(List<String> items) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: items
            .map(
              (text) => pw.Text(
                text,
                style: pw.TextStyle(
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  static pw.Widget _buildStatsTable(
    List<StudentAttendanceStats> rows, {
    required double threshold,
  }) {
    const headerBg = PdfColor.fromInt(0xFF0F766E);
    const lowBg = PdfColor.fromInt(0xFFFEE2E2);
    const lowText = PdfColor.fromInt(0xFFB91C1C);

    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      columnWidths: const {
        0: pw.FixedColumnWidth(28),
        1: pw.FlexColumnWidth(1.5),
        2: pw.FlexColumnWidth(2.6),
        3: pw.FixedColumnWidth(42),
        4: pw.FixedColumnWidth(42),
        5: pw.FixedColumnWidth(42),
        6: pw.FixedColumnWidth(54),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: headerBg),
          repeat: true,
          children: ['#', 'Roll No', 'Name', 'P', 'A', 'L', '%']
              .map(
                (h) => pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 6,
                  ),
                  child: pw.Text(
                    h,
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 9.5,
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        for (var i = 0; i < rows.length; i++)
          () {
            final r = rows[i];
            final isLow = r.totalLectures > 0 && r.percentage < threshold;
            final style = pw.TextStyle(
              fontSize: 9,
              color: isLow ? lowText : PdfColors.black,
              fontWeight: isLow ? pw.FontWeight.bold : pw.FontWeight.normal,
            );
            return pw.TableRow(
              decoration: isLow
                  ? const pw.BoxDecoration(color: lowBg)
                  : (i.isOdd
                      ? const pw.BoxDecoration(color: PdfColors.grey50)
                      : null),
              children: [
                '${i + 1}',
                r.student.rollNo,
                r.student.name,
                '${r.present}',
                '${r.absent}',
                '${r.leave}',
                AppFormatters.formatPercent(r.percentage),
              ]
                  .map(
                    (cell) => pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 5,
                      ),
                      child: pw.Text(cell, style: style),
                    ),
                  )
                  .toList(),
            );
          }(),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Excel Generation
  // ---------------------------------------------------------------------------

  static Uint8List buildLectureExcel(LectureReportData data) {
    final excel = Excel.createExcel();
    final sheet = excel['Attendance'];
    excel.delete('Sheet1');

    sheet.appendRow([
      TextCellValue('Attendly Lecture Report'),
    ]);
    sheet.appendRow([
      TextCellValue('Section'),
      TextCellValue(data.section.name),
      TextCellValue('Subject'),
      TextCellValue(data.subject.name),
    ]);
    sheet.appendRow([
      TextCellValue('Date'),
      TextCellValue(data.lecture.date),
      TextCellValue('Time'),
      TextCellValue(data.lecture.time),
    ]);
    sheet.appendRow([]);
    sheet.appendRow([
      TextCellValue('Roll No'),
      TextCellValue('Student Name'),
      TextCellValue('Status'),
    ]);

    for (final row in data.rows) {
      sheet.appendRow([
        TextCellValue(row.student.rollNo),
        TextCellValue(row.student.name),
        TextCellValue(row.status.label),
      ]);
    }

    final encoded = excel.save();
    return Uint8List.fromList(encoded ?? const []);
  }

  static Uint8List buildStatsExcel({
    required String title,
    required String sectionName,
    required String scopeLabel,
    required double threshold,
    required List<StudentAttendanceStats> rows,
  }) {
    final excel = Excel.createExcel();
    final sheet = excel['Report'];
    excel.delete('Sheet1');

    sheet.appendRow([TextCellValue(title)]);
    sheet.appendRow([
      TextCellValue('Section'),
      TextCellValue(sectionName),
      TextCellValue('Scope'),
      TextCellValue(scopeLabel),
    ]);
    sheet.appendRow([
      TextCellValue('Minimum Threshold'),
      DoubleCellValue(threshold),
    ]);
    sheet.appendRow([]);
    sheet.appendRow([
      TextCellValue('Roll No'),
      TextCellValue('Student Name'),
      TextCellValue('Present'),
      TextCellValue('Absent'),
      TextCellValue('Leave'),
      TextCellValue('Total'),
      TextCellValue('Percentage'),
      TextCellValue('Standing'),
    ]);

    for (final r in rows) {
      final isLow = r.totalLectures > 0 && r.percentage < threshold;
      sheet.appendRow([
        TextCellValue(r.student.rollNo),
        TextCellValue(r.student.name),
        IntCellValue(r.present),
        IntCellValue(r.absent),
        IntCellValue(r.leave),
        IntCellValue(r.totalLectures),
        DoubleCellValue(double.parse(r.percentage.toStringAsFixed(1))),
        TextCellValue(isLow ? 'Below Threshold' : 'OK'),
      ]);
    }

    final encoded = excel.save();
    return Uint8List.fromList(encoded ?? const []);
  }

  // ---------------------------------------------------------------------------
  // PNG Capture & Share Helpers
  // ---------------------------------------------------------------------------

  static Future<Uint8List> captureWidgetToPng(GlobalKey boundaryKey) async {
    final context = boundaryKey.currentContext;
    if (context == null) {
      throw StateError('Report preview is not ready to capture.');
    }
    final boundary = context.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) {
      throw StateError('RenderRepaintBoundary not found.');
    }

    // Clamp pixelRatio so large reports stay within Android GPU texture limits.
    final height = boundary.size.height;
    final pixelRatio = height > 2400 ? 1.5 : 2.5;
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (byteData == null) {
      throw StateError('Failed to encode PNG image.');
    }
    return byteData.buffer.asUint8List();
  }

  static Future<void> shareBytes({
    required Uint8List bytes,
    required String fileName,
    required String subject,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final file = File(p.join(tempDir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: subject,
      ),
    );
  }

  static Future<void> printPdf(Uint8List pdfBytes, String name) async {
    await Printing.layoutPdf(
      name: name,
      onLayout: (_) async => pdfBytes,
    );
  }
}
