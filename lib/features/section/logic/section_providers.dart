import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:attendly/data/db/app_database.dart';
import 'package:attendly/data/models/report_models.dart';
import 'package:attendly/data/providers/database_provider.dart';

final sectionStreamProvider = StreamProvider.family<Section?, int>((ref, id) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.sections)..where((t) => t.id.equals(id)))
      .watchSingleOrNull();
});

final studentsBySectionProvider =
    StreamProvider.family<List<Student>, int>((ref, sectionId) {
  final db = ref.watch(databaseProvider);
  return db.watchStudents(sectionId);
});

final subjectsBySectionProvider =
    StreamProvider.family<List<Subject>, int>((ref, sectionId) {
  final db = ref.watch(databaseProvider);
  return db.watchSubjects(sectionId);
});

final lecturesBySubjectProvider =
    StreamProvider.family<List<LectureWithSummary>, int>((ref, subjectId) {
  final db = ref.watch(databaseProvider);
  return db.watchLecturesForSubject(subjectId);
});
