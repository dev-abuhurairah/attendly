import 'package:attendly/data/db/app_database.dart';

enum AttendanceStatus {
  present('Present', 'P'),
  absent('Absent', 'A'),
  leave('Leave', 'L');

  const AttendanceStatus(this.label, this.shortCode);

  final String label;
  final String shortCode;

  /// Cycles Present -> Absent -> Leave -> Present.
  AttendanceStatus next() {
    switch (this) {
      case AttendanceStatus.present:
        return AttendanceStatus.absent;
      case AttendanceStatus.absent:
        return AttendanceStatus.leave;
      case AttendanceStatus.leave:
        return AttendanceStatus.present;
    }
  }
}

class SectionSummary {
  const SectionSummary({
    required this.section,
    required this.studentCount,
    required this.subjectCount,
  });

  final Section section;
  final int studentCount;
  final int subjectCount;
}

class BulkImportOutcome {
  const BulkImportOutcome({
    required this.insertedCount,
    required this.duplicateCount,
  });

  final int insertedCount;
  final int duplicateCount;
}

class LectureWithSummary {
  const LectureWithSummary({
    required this.lecture,
    required this.presentCount,
    required this.absentCount,
    required this.leaveCount,
  });

  final Lecture lecture;
  final int presentCount;
  final int absentCount;
  final int leaveCount;

  int get totalCount => presentCount + absentCount + leaveCount;
}

class LectureReportRow {
  const LectureReportRow({
    required this.student,
    required this.status,
  });

  final Student student;
  final AttendanceStatus status;
}

class LectureReportData {
  const LectureReportData({
    required this.section,
    required this.subject,
    required this.lecture,
    required this.rows,
  });

  final Section section;
  final Subject subject;
  final Lecture lecture;
  final List<LectureReportRow> rows;

  int get presentCount =>
      rows.where((r) => r.status == AttendanceStatus.present).length;
  int get absentCount =>
      rows.where((r) => r.status == AttendanceStatus.absent).length;
  int get leaveCount =>
      rows.where((r) => r.status == AttendanceStatus.leave).length;
}

class StudentAttendanceStats {
  const StudentAttendanceStats({
    required this.student,
    required this.present,
    required this.absent,
    required this.leave,
    required this.totalLectures,
  });

  final Student student;
  final int present;
  final int absent;
  final int leave;
  final int totalLectures;

  double get percentage =>
      totalLectures > 0 ? (present / totalLectures) * 100.0 : 0.0;
}

class LectureTrendPoint {
  const LectureTrendPoint({
    required this.lecture,
    required this.present,
    required this.absent,
    required this.leave,
  });

  final Lecture lecture;
  final int present;
  final int absent;
  final int leave;

  int get total => present + absent + leave;
  double get attendanceRate => total > 0 ? (present / total) * 100.0 : 0.0;
}

class SubjectReportData {
  const SubjectReportData({
    required this.section,
    required this.subject,
    required this.rows,
    required this.trend,
    required this.totalLectures,
  });

  final Section section;
  final Subject subject;
  final List<StudentAttendanceStats> rows;
  final List<LectureTrendPoint> trend;
  final int totalLectures;

  int get totalPresent => rows.fold(0, (sum, r) => sum + r.present);
  int get totalAbsent => rows.fold(0, (sum, r) => sum + r.absent);
  int get totalLeave => rows.fold(0, (sum, r) => sum + r.leave);
  int get totalRecords => totalPresent + totalAbsent + totalLeave;
  double get overallPercentage =>
      totalRecords > 0 ? (totalPresent / totalRecords) * 100.0 : 0.0;
}

class SubjectBreakdown {
  const SubjectBreakdown({
    required this.subject,
    required this.lectureCount,
    required this.presentCount,
    required this.absentCount,
    required this.leaveCount,
  });

  final Subject subject;
  final int lectureCount;
  final int presentCount;
  final int absentCount;
  final int leaveCount;

  int get total => presentCount + absentCount + leaveCount;
  double get rate => total > 0 ? (presentCount / total) * 100.0 : 0.0;
}

class SemesterReportData {
  const SemesterReportData({
    required this.semester,
    required this.section,
    required this.rows,
    required this.subjectBreakdowns,
    required this.totalLectures,
  });

  final Semester semester;
  final Section section;
  final List<StudentAttendanceStats> rows;
  final List<SubjectBreakdown> subjectBreakdowns;
  final int totalLectures;

  int get totalPresent => rows.fold(0, (sum, r) => sum + r.present);
  int get totalAbsent => rows.fold(0, (sum, r) => sum + r.absent);
  int get totalLeave => rows.fold(0, (sum, r) => sum + r.leave);
  int get totalRecords => totalPresent + totalAbsent + totalLeave;
  double get overallPercentage =>
      totalRecords > 0 ? (totalPresent / totalRecords) * 100.0 : 0.0;
}
