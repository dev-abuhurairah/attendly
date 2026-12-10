import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:attendly/data/db/app_database.dart';
import 'package:attendly/data/models/report_models.dart';
import 'package:attendly/data/providers/database_provider.dart';

final activeSemesterIdProvider = Provider<int?>((ref) {
  final settings = ref.watch(settingsStreamProvider).value;
  final semesters = ref.watch(semestersStreamProvider).value;
  if (settings?.activeSemesterId != null) {
    final exists = semesters?.any((s) => s.id == settings!.activeSemesterId) ?? true;
    if (exists) return settings!.activeSemesterId;
  }
  if (semesters != null && semesters.isNotEmpty) {
    return semesters.first.id;
  }
  return null;
});

final activeSemesterProvider = Provider<Semester?>((ref) {
  final activeId = ref.watch(activeSemesterIdProvider);
  final semesters = ref.watch(semestersStreamProvider).value;
  if (activeId == null || semesters == null) return null;
  for (final sem in semesters) {
    if (sem.id == activeId) return sem;
  }
  return semesters.isNotEmpty ? semesters.first : null;
});

final sectionsForActiveSemesterProvider =
    StreamProvider<List<SectionSummary>>((ref) {
  final db = ref.watch(databaseProvider);
  final semesterId = ref.watch(activeSemesterIdProvider);
  if (semesterId == null) {
    return Stream.value(const <SectionSummary>[]);
  }
  return db.watchSectionSummaries(semesterId);
});

class HomeController {
  HomeController(this._ref);

  final Ref _ref;

  AppDatabase get _db => _ref.read(databaseProvider);

  Future<void> selectSemester(int semesterId) {
    return _db.updateSettings(activeSemesterId: semesterId);
  }

  Future<int> createSemester(String name) {
    return _db.createSemester(name);
  }

  Future<void> renameSemester(int id, String name) {
    return _db.renameSemester(id, name);
  }

  Future<void> deleteSemester(int id) {
    return _db.deleteSemester(id);
  }

  Future<int> createSection({required int semesterId, required String name}) {
    return _db.createSection(semesterId: semesterId, name: name);
  }

  Future<void> renameSection(int id, String name) {
    return _db.updateSection(id, name);
  }

  Future<void> deleteSection(int id) {
    return _db.deleteSection(id);
  }
}

final homeControllerProvider = Provider<HomeController>((ref) {
  return HomeController(ref);
});
