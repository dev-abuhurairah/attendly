import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:attendly/data/models/report_models.dart';

part 'app_database.g.dart';

class Semesters extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class Sections extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get semesterId =>
      integer().references(Semesters, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@TableIndex(name: 'idx_students_section', columns: {#sectionId})
class Students extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sectionId =>
      integer().references(Sections, #id, onDelete: KeyAction.cascade)();
  TextColumn get rollNo => text().withLength(min: 1, max: 40)();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<Set<Column>> get uniqueKeys => [
        {sectionId, rollNo},
      ];
}

@TableIndex(name: 'idx_subjects_section', columns: {#sectionId})
class Subjects extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sectionId =>
      integer().references(Sections, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  IntColumn get creditHours => integer().withDefault(const Constant(3))();
  IntColumn get totalLectures => integer().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@TableIndex(name: 'idx_lectures_subject', columns: {#subjectId})
class Lectures extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get subjectId =>
      integer().references(Subjects, #id, onDelete: KeyAction.cascade)();
  TextColumn get date => text()(); // ISO YYYY-MM-DD
  TextColumn get time => text()();
  TextColumn get topic => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@TableIndex(name: 'idx_records_lecture', columns: {#lectureId})
@TableIndex(name: 'idx_records_student', columns: {#studentId})
class AttendanceRecords extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get lectureId =>
      integer().references(Lectures, #id, onDelete: KeyAction.cascade)();
  IntColumn get studentId =>
      integer().references(Students, #id, onDelete: KeyAction.cascade)();
  IntColumn get status => intEnum<AttendanceStatus>()();

  @override
  List<Set<Column>> get uniqueKeys => [
        {lectureId, studentId},
      ];
}

@DataClassName('AppSetting')
class AppSettingsTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get themeModeIndex => integer().withDefault(const Constant(0))();
  RealColumn get threshold => real().withDefault(const Constant(75.0))();
  BoolColumn get appLockEnabled =>
      boolean().withDefault(const Constant(false))();
  TextColumn get pinCode => text().nullable()();
  IntColumn get activeSemesterId => integer().nullable()();
}

Future<String> getDatabaseFilePath() async {
  final dir = await getApplicationDocumentsDirectory();
  return p.join(dir.path, 'attendly_db.sqlite');
}

@DriftDatabase(tables: [
  Semesters,
  Sections,
  Students,
  Subjects,
  Lectures,
  AttendanceRecords,
  AppSettingsTable,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(
          executor ??
              driftDatabase(
                name: 'attendly_db',
                native: const DriftNativeOptions(
                  databasePath: getDatabaseFilePath,
                ),
              ),
        );

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          await _ensureDefaults();
        },
      );

  Future<void> _ensureDefaults() async {
    final existingSemesters = await select(semesters).get();
    int? activeId;
    if (existingSemesters.isEmpty) {
      activeId = await into(semesters).insert(
        SemestersCompanion.insert(name: 'Fall 2026'),
      );
    } else {
      activeId = existingSemesters.first.id;
    }

    final existingSettings = await select(appSettingsTable).get();
    if (existingSettings.isEmpty) {
      await into(appSettingsTable).insert(
        AppSettingsTableCompanion.insert(
          id: const Value(1),
          themeModeIndex: const Value(0),
          threshold: const Value(75.0),
          appLockEnabled: const Value(false),
          activeSemesterId: Value(activeId),
        ),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Settings
  // ---------------------------------------------------------------------------

  Stream<AppSetting> watchSettings() {
    return (select(appSettingsTable)..where((t) => t.id.equals(1)))
        .watchSingle();
  }

  Future<AppSetting> getSettings() {
    return (select(appSettingsTable)..where((t) => t.id.equals(1))).getSingle();
  }

  Future<void> updateSettings({
    int? themeModeIndex,
    double? threshold,
    bool? appLockEnabled,
    String? pinCode,
    bool clearPin = false,
    int? activeSemesterId,
  }) async {
    await (update(appSettingsTable)..where((t) => t.id.equals(1))).write(
      AppSettingsTableCompanion(
        themeModeIndex: themeModeIndex != null
            ? Value(themeModeIndex)
            : const Value.absent(),
        threshold: threshold != null ? Value(threshold) : const Value.absent(),
        appLockEnabled: appLockEnabled != null
            ? Value(appLockEnabled)
            : const Value.absent(),
        pinCode: clearPin
            ? const Value(null)
            : (pinCode != null ? Value(pinCode) : const Value.absent()),
        activeSemesterId: activeSemesterId != null
            ? Value(activeSemesterId)
            : const Value.absent(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Semesters
  // ---------------------------------------------------------------------------

  Stream<List<Semester>> watchSemesters() {
    return (select(semesters)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Future<int> createSemester(String name) async {
    final id = await into(semesters).insert(
      SemestersCompanion.insert(name: name.trim()),
    );
    await updateSettings(activeSemesterId: id);
    return id;
  }

  Future<void> renameSemester(int id, String name) async {
    await (update(semesters)..where((t) => t.id.equals(id))).write(
      SemestersCompanion(name: Value(name.trim())),
    );
  }

  Future<void> deleteSemester(int id) async {
    await (delete(semesters)..where((t) => t.id.equals(id))).go();
    final remaining = await select(semesters).get();
    if (remaining.isEmpty) {
      final newId = await into(semesters)
          .insert(SemestersCompanion.insert(name: 'Semester 1'));
      await updateSettings(activeSemesterId: newId);
    } else {
      final settings = await getSettings();
      if (settings.activeSemesterId == id) {
        await updateSettings(activeSemesterId: remaining.first.id);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Sections
  // ---------------------------------------------------------------------------

  Stream<List<SectionSummary>> watchSectionSummaries(int semesterId) {
    final query = customSelect(
      '''
      SELECT
        s.id,
        s.semester_id,
        s.name,
        s.created_at,
        (SELECT COUNT(*) FROM students st WHERE st.section_id = s.id) AS student_count,
        (SELECT COUNT(*) FROM subjects sub WHERE sub.section_id = s.id) AS subject_count
      FROM sections s
      WHERE s.semester_id = ?
      ORDER BY s.name COLLATE NOCASE ASC
      ''',
      variables: [Variable.withInt(semesterId)],
      readsFrom: {sections, students, subjects},
    );

    return query.watch().map((rows) {
      return rows.map((row) {
        final section = sections.map(row.data);
        return SectionSummary(
          section: section,
          studentCount: row.read<int>('student_count'),
          subjectCount: row.read<int>('subject_count'),
        );
      }).toList();
    });
  }

  Future<int> createSection({
    required int semesterId,
    required String name,
  }) {
    return into(sections).insert(
      SectionsCompanion.insert(
        semesterId: semesterId,
        name: name.trim(),
      ),
    );
  }

  Future<void> updateSection(int id, String name) {
    return (update(sections)..where((t) => t.id.equals(id))).write(
      SectionsCompanion(name: Value(name.trim())),
    );
  }

  Future<void> deleteSection(int id) {
    return (delete(sections)..where((t) => t.id.equals(id))).go();
  }

  Future<Section?> getSectionById(int id) {
    return (select(sections)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  // ---------------------------------------------------------------------------
  // Students
  // ---------------------------------------------------------------------------

  Stream<List<Student>> watchStudents(int sectionId, {String search = ''}) {
    final q = search.trim().toLowerCase();
    final stmt = select(students)
      ..where((t) {
        final base = t.sectionId.equals(sectionId);
        if (q.isEmpty) return base;
        return base &
            (t.rollNo.lower().like('%$q%') | t.name.lower().like('%$q%'));
      })
      ..orderBy([(t) => OrderingTerm.asc(t.rollNo)]);
    return stmt.watch();
  }

  Future<List<Student>> getStudentsForSection(int sectionId) {
    return (select(students)
          ..where((t) => t.sectionId.equals(sectionId))
          ..orderBy([(t) => OrderingTerm.asc(t.rollNo)]))
        .get();
  }

  Future<bool> isRollNoTaken({
    required int sectionId,
    required String rollNo,
    int? excludeStudentId,
  }) async {
    final normalized = rollNo.trim().toLowerCase();
    final existing = await (select(students)
          ..where((t) => t.sectionId.equals(sectionId)))
        .get();
    return existing.any(
      (s) =>
          s.id != excludeStudentId &&
          s.rollNo.trim().toLowerCase() == normalized,
    );
  }

  Future<int> createStudent({
    required int sectionId,
    required String rollNo,
    required String name,
  }) {
    return into(students).insert(
      StudentsCompanion.insert(
        sectionId: sectionId,
        rollNo: rollNo.trim(),
        name: name.trim(),
      ),
    );
  }

  Future<void> updateStudent({
    required int id,
    required String rollNo,
    required String name,
  }) {
    return (update(students)..where((t) => t.id.equals(id))).write(
      StudentsCompanion(
        rollNo: Value(rollNo.trim()),
        name: Value(name.trim()),
      ),
    );
  }

  Future<void> restoreStudent(Student student) {
    return into(students).insert(
      StudentsCompanion.insert(
        id: Value(student.id),
        sectionId: student.sectionId,
        rollNo: student.rollNo,
        name: student.name,
        createdAt: Value(student.createdAt),
      ),
      mode: InsertMode.insertOrReplace,
    );
  }

  Future<void> deleteStudent(int id) {
    return (delete(students)..where((t) => t.id.equals(id))).go();
  }

  Future<BulkImportOutcome> insertStudentsBulk({
    required int sectionId,
    required List<({String rollNo, String name})> entries,
  }) async {
    return transaction(() async {
      final existing = await getStudentsForSection(sectionId);
      final existingRolls =
          existing.map((e) => e.rollNo.trim().toLowerCase()).toSet();

      final toInsert = <StudentsCompanion>[];
      var duplicates = 0;

      for (final entry in entries) {
        final roll = entry.rollNo.trim();
        final name = entry.name.trim();
        if (roll.isEmpty || name.isEmpty) continue;
        final key = roll.toLowerCase();
        if (existingRolls.contains(key)) {
          duplicates++;
          continue;
        }
        existingRolls.add(key);
        toInsert.add(
          StudentsCompanion.insert(
            sectionId: sectionId,
            rollNo: roll,
            name: name,
          ),
        );
      }

      if (toInsert.isNotEmpty) {
        await batch((b) {
          b.insertAll(students, toInsert);
        });
      }

      return BulkImportOutcome(
        insertedCount: toInsert.length,
        duplicateCount: duplicates,
      );
    });
  }

  // ---------------------------------------------------------------------------
  // Subjects
  // ---------------------------------------------------------------------------

  Stream<List<Subject>> watchSubjects(int sectionId) {
    return (select(subjects)
          ..where((t) => t.sectionId.equals(sectionId))
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Future<List<Subject>> getSubjectsForSection(int sectionId) {
    return (select(subjects)
          ..where((t) => t.sectionId.equals(sectionId))
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
  }

  Future<int> createSubject({
    required int sectionId,
    required String name,
    required int creditHours,
    int? totalLectures,
  }) {
    return into(subjects).insert(
      SubjectsCompanion.insert(
        sectionId: sectionId,
        name: name.trim(),
        creditHours: Value(creditHours),
        totalLectures: Value(totalLectures),
      ),
    );
  }

  Future<void> updateSubject({
    required int id,
    required String name,
    required int creditHours,
    int? totalLectures,
  }) {
    return (update(subjects)..where((t) => t.id.equals(id))).write(
      SubjectsCompanion(
        name: Value(name.trim()),
        creditHours: Value(creditHours),
        totalLectures: Value(totalLectures),
      ),
    );
  }

  Future<void> deleteSubject(int id) {
    return (delete(subjects)..where((t) => t.id.equals(id))).go();
  }

  // ---------------------------------------------------------------------------
  // Lectures & Attendance
  // ---------------------------------------------------------------------------

  Stream<List<LectureWithSummary>> watchLecturesForSubject(int subjectId) {
    final query = customSelect(
      '''
      SELECT
        l.id,
        l.subject_id,
        l.date,
        l.time,
        l.topic,
        l.created_at,
        COALESCE(SUM(CASE WHEN ar.status = 0 THEN 1 ELSE 0 END), 0) AS present_count,
        COALESCE(SUM(CASE WHEN ar.status = 1 THEN 1 ELSE 0 END), 0) AS absent_count,
        COALESCE(SUM(CASE WHEN ar.status = 2 THEN 1 ELSE 0 END), 0) AS leave_count
      FROM lectures l
      LEFT JOIN attendance_records ar ON ar.lecture_id = l.id
      WHERE l.subject_id = ?
      GROUP BY l.id
      ORDER BY l.date DESC, l.created_at DESC
      ''',
      variables: [Variable.withInt(subjectId)],
      readsFrom: {lectures, attendanceRecords},
    );

    return query.watch().map((rows) {
      return rows.map((row) {
        return LectureWithSummary(
          lecture: lectures.map(row.data),
          presentCount: row.read<int>('present_count'),
          absentCount: row.read<int>('absent_count'),
          leaveCount: row.read<int>('leave_count'),
        );
      }).toList();
    });
  }

  Future<int> saveNewLectureAttendance({
    required int subjectId,
    required String date,
    required String time,
    String? topic,
    required Map<int, AttendanceStatus> statuses,
  }) {
    return transaction(() async {
      final lectureId = await into(lectures).insert(
        LecturesCompanion.insert(
          subjectId: subjectId,
          date: date,
          time: time,
          topic: Value(
            topic != null && topic.trim().isNotEmpty ? topic.trim() : null,
          ),
        ),
      );

      final companions = statuses.entries
          .map(
            (e) => AttendanceRecordsCompanion.insert(
              lectureId: lectureId,
              studentId: e.key,
              status: e.value,
            ),
          )
          .toList();

      if (companions.isNotEmpty) {
        await batch((b) {
          b.insertAll(attendanceRecords, companions);
        });
      }
      return lectureId;
    });
  }

  Future<void> updateLectureAttendance({
    required int lectureId,
    required String date,
    required String time,
    String? topic,
    required Map<int, AttendanceStatus> statuses,
  }) {
    return transaction(() async {
      await (update(lectures)..where((t) => t.id.equals(lectureId))).write(
        LecturesCompanion(
          date: Value(date),
          time: Value(time),
          topic: Value(
            topic != null && topic.trim().isNotEmpty ? topic.trim() : null,
          ),
        ),
      );

      await (delete(attendanceRecords)
            ..where((t) => t.lectureId.equals(lectureId)))
          .go();

      final companions = statuses.entries
          .map(
            (e) => AttendanceRecordsCompanion.insert(
              lectureId: lectureId,
              studentId: e.key,
              status: e.value,
            ),
          )
          .toList();

      if (companions.isNotEmpty) {
        await batch((b) {
          b.insertAll(attendanceRecords, companions);
        });
      }
    });
  }

  Future<void> deleteLecture(int lectureId) {
    return (delete(lectures)..where((t) => t.id.equals(lectureId))).go();
  }

  Future<Map<int, AttendanceStatus>> getAttendanceMapForLecture(
    int lectureId,
  ) async {
    final rows = await (select(attendanceRecords)
          ..where((t) => t.lectureId.equals(lectureId)))
        .get();
    return {for (final r in rows) r.studentId: r.status};
  }

  // ---------------------------------------------------------------------------
  // Reports & Statistics (Single-Query Aggregations)
  // ---------------------------------------------------------------------------

  Future<LectureReportData?> getLectureReport(int lectureId) async {
    final lecture = await (select(lectures)
          ..where((t) => t.id.equals(lectureId)))
        .getSingleOrNull();
    if (lecture == null) return null;

    final subject = await (select(subjects)
          ..where((t) => t.id.equals(lecture.subjectId)))
        .getSingleOrNull();
    if (subject == null) return null;

    final section = await getSectionById(subject.sectionId);
    if (section == null) return null;

    final query = await customSelect(
      '''
      SELECT
        st.id,
        st.section_id,
        st.roll_no,
        st.name,
        st.created_at,
        COALESCE(ar.status, 1) AS status_code
      FROM students st
      LEFT JOIN attendance_records ar
        ON ar.student_id = st.id AND ar.lecture_id = ?
      WHERE st.section_id = ?
      ORDER BY st.roll_no COLLATE NOCASE ASC
      ''',
      variables: [
        Variable.withInt(lectureId),
        Variable.withInt(section.id),
      ],
    ).get();

    final rows = query.map((row) {
      final student = students.map(row.data);
      final code = row.read<int>('status_code');
      final status = AttendanceStatus.values[code.clamp(0, 2)];
      return LectureReportRow(student: student, status: status);
    }).toList();

    return LectureReportData(
      section: section,
      subject: subject,
      lecture: lecture,
      rows: rows,
    );
  }

  Future<SubjectReportData?> getSubjectReport(int subjectId) async {
    final subject = await (select(subjects)
          ..where((t) => t.id.equals(subjectId)))
        .getSingleOrNull();
    if (subject == null) return null;

    final section = await getSectionById(subject.sectionId);
    if (section == null) return null;

    final studentRows = await customSelect(
      '''
      SELECT
        st.id,
        st.section_id,
        st.roll_no,
        st.name,
        st.created_at,
        COALESCE(SUM(CASE WHEN ar.status = 0 THEN 1 ELSE 0 END), 0) AS present_count,
        COALESCE(SUM(CASE WHEN ar.status = 1 THEN 1 ELSE 0 END), 0) AS absent_count,
        COALESCE(SUM(CASE WHEN ar.status = 2 THEN 1 ELSE 0 END), 0) AS leave_count,
        COUNT(ar.id) AS marked_count
      FROM students st
      LEFT JOIN attendance_records ar
        ON ar.student_id = st.id
        AND ar.lecture_id IN (SELECT id FROM lectures WHERE subject_id = ?)
      WHERE st.section_id = ?
      GROUP BY st.id
      ORDER BY st.roll_no COLLATE NOCASE ASC
      ''',
      variables: [
        Variable.withInt(subjectId),
        Variable.withInt(section.id),
      ],
    ).get();

    final lectureCountRows = await customSelect(
      'SELECT COUNT(*) AS cnt FROM lectures WHERE subject_id = ?',
      variables: [Variable.withInt(subjectId)],
    ).getSingle();
    final totalLectures = lectureCountRows.read<int>('cnt');

    final stats = studentRows.map((row) {
      final marked = row.read<int>('marked_count');
      final denom = marked > 0 ? marked : totalLectures;
      return StudentAttendanceStats(
        student: students.map(row.data),
        present: row.read<int>('present_count'),
        absent: row.read<int>('absent_count'),
        leave: row.read<int>('leave_count'),
        totalLectures: denom,
      );
    }).toList();

    final trendRows = await customSelect(
      '''
      SELECT
        l.id,
        l.subject_id,
        l.date,
        l.time,
        l.topic,
        l.created_at,
        COALESCE(SUM(CASE WHEN ar.status = 0 THEN 1 ELSE 0 END), 0) AS present_count,
        COALESCE(SUM(CASE WHEN ar.status = 1 THEN 1 ELSE 0 END), 0) AS absent_count,
        COALESCE(SUM(CASE WHEN ar.status = 2 THEN 1 ELSE 0 END), 0) AS leave_count
      FROM lectures l
      LEFT JOIN attendance_records ar ON ar.lecture_id = l.id
      WHERE l.subject_id = ?
      GROUP BY l.id
      ORDER BY l.date ASC, l.created_at ASC
      ''',
      variables: [Variable.withInt(subjectId)],
    ).get();

    final trend = trendRows.map((row) {
      return LectureTrendPoint(
        lecture: lectures.map(row.data),
        present: row.read<int>('present_count'),
        absent: row.read<int>('absent_count'),
        leave: row.read<int>('leave_count'),
      );
    }).toList();

    return SubjectReportData(
      section: section,
      subject: subject,
      rows: stats,
      trend: trend,
      totalLectures: totalLectures,
    );
  }

  Future<SemesterReportData?> getSemesterSectionReport(int sectionId) async {
    final section = await getSectionById(sectionId);
    if (section == null) return null;

    final semester = await (select(semesters)
          ..where((t) => t.id.equals(section.semesterId)))
        .getSingleOrNull();
    if (semester == null) return null;

    final studentRows = await customSelect(
      '''
      SELECT
        st.id,
        st.section_id,
        st.roll_no,
        st.name,
        st.created_at,
        COALESCE(SUM(CASE WHEN ar.status = 0 THEN 1 ELSE 0 END), 0) AS present_count,
        COALESCE(SUM(CASE WHEN ar.status = 1 THEN 1 ELSE 0 END), 0) AS absent_count,
        COALESCE(SUM(CASE WHEN ar.status = 2 THEN 1 ELSE 0 END), 0) AS leave_count,
        COUNT(ar.id) AS marked_count
      FROM students st
      LEFT JOIN attendance_records ar
        ON ar.student_id = st.id
        AND ar.lecture_id IN (
          SELECT l.id FROM lectures l
          INNER JOIN subjects sub ON sub.id = l.subject_id
          WHERE sub.section_id = ?
        )
      WHERE st.section_id = ?
      GROUP BY st.id
      ORDER BY st.roll_no COLLATE NOCASE ASC
      ''',
      variables: [
        Variable.withInt(sectionId),
        Variable.withInt(sectionId),
      ],
    ).get();

    final subjectRows = await customSelect(
      '''
      SELECT
        sub.id,
        sub.section_id,
        sub.name,
        sub.credit_hours,
        sub.total_lectures,
        sub.created_at,
        COUNT(DISTINCT l.id) AS lecture_count,
        COALESCE(SUM(CASE WHEN ar.status = 0 THEN 1 ELSE 0 END), 0) AS present_count,
        COALESCE(SUM(CASE WHEN ar.status = 1 THEN 1 ELSE 0 END), 0) AS absent_count,
        COALESCE(SUM(CASE WHEN ar.status = 2 THEN 1 ELSE 0 END), 0) AS leave_count
      FROM subjects sub
      LEFT JOIN lectures l ON l.subject_id = sub.id
      LEFT JOIN attendance_records ar ON ar.lecture_id = l.id
      WHERE sub.section_id = ?
      GROUP BY sub.id
      ORDER BY sub.name COLLATE NOCASE ASC
      ''',
      variables: [Variable.withInt(sectionId)],
    ).get();

    final breakdowns = subjectRows.map((row) {
      return SubjectBreakdown(
        subject: subjects.map(row.data),
        lectureCount: row.read<int>('lecture_count'),
        presentCount: row.read<int>('present_count'),
        absentCount: row.read<int>('absent_count'),
        leaveCount: row.read<int>('leave_count'),
      );
    }).toList();

    final totalLectures =
        breakdowns.fold<int>(0, (sum, b) => sum + b.lectureCount);

    final stats = studentRows.map((row) {
      final marked = row.read<int>('marked_count');
      final denom = marked > 0 ? marked : totalLectures;
      return StudentAttendanceStats(
        student: students.map(row.data),
        present: row.read<int>('present_count'),
        absent: row.read<int>('absent_count'),
        leave: row.read<int>('leave_count'),
        totalLectures: denom,
      );
    }).toList();

    return SemesterReportData(
      semester: semester,
      section: section,
      rows: stats,
      subjectBreakdowns: breakdowns,
      totalLectures: totalLectures,
    );
  }
}
