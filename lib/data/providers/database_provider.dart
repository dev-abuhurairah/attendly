import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:attendly/data/db/app_database.dart';

/// Incremented whenever the SQLite file is replaced (e.g. restore backup)
/// so [databaseProvider] closes the old handle and opens a fresh instance.
class DatabaseRevisionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final databaseRevisionProvider =
    NotifierProvider<DatabaseRevisionNotifier, int>(
  DatabaseRevisionNotifier.new,
);

final databaseProvider = Provider<AppDatabase>((ref) {
  ref.watch(databaseRevisionProvider);
  final db = AppDatabase();
  ref.onDispose(() {
    db.close();
  });
  return db;
});

final settingsStreamProvider = StreamProvider<AppSetting>((ref) {
  final db = ref.watch(databaseProvider);
  return db.watchSettings();
});

final themeModeProvider = Provider<ThemeMode>((ref) {
  final settings = ref.watch(settingsStreamProvider).value;
  final index = settings?.themeModeIndex ?? 0;
  return switch (index) {
    1 => ThemeMode.light,
    2 => ThemeMode.dark,
    _ => ThemeMode.system,
  };
});

final thresholdProvider = Provider<double>((ref) {
  return ref.watch(settingsStreamProvider).value?.threshold ?? 75.0;
});

final semestersStreamProvider = StreamProvider<List<Semester>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.watchSemesters();
});

class DatabaseBackupService {
  DatabaseBackupService(this._ref);

  final Ref _ref;

  /// Flushes WAL changes and shares a timestamped `.sqlite` backup file.
  Future<String> exportBackup({bool share = true}) async {
    final db = _ref.read(databaseProvider);
    await db.customStatement('PRAGMA wal_checkpoint(TRUNCATE);');

    final dbPath = await getDatabaseFilePath();
    final source = File(dbPath);
    if (!await source.exists()) {
      throw StateError('Database file does not exist yet.');
    }

    final tempDir = await getTemporaryDirectory();
    final now = DateTime.now();
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    final backupPath = p.join(tempDir.path, 'attendly_backup_$stamp.sqlite');
    await source.copy(backupPath);

    if (share) {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(backupPath)],
          subject: 'Attendly Backup ($stamp)',
          text: 'Attendly offline attendance database backup.',
        ),
      );
    }
    return backupPath;
  }

  /// Validates and restores a picked `.sqlite` backup file, reloading all providers.
  Future<void> restoreBackupFromBytes(Uint8List bytes) async {
    const sqliteHeader = 'SQLite format 3\x00';
    if (bytes.length < 100 ||
        String.fromCharCodes(bytes.sublist(0, 16)) != sqliteHeader) {
      throw const FormatException(
        'Selected file is not a valid Attendly SQLite backup.',
      );
    }

    final dbPath = await getDatabaseFilePath();
    final oldDb = _ref.read(databaseProvider);
    await oldDb.close();

    for (final suffix in ['', '-wal', '-shm', '-journal']) {
      final f = File('$dbPath$suffix');
      if (await f.exists()) {
        await f.delete();
      }
    }

    final target = File(dbPath);
    await target.parent.create(recursive: true);
    await target.writeAsBytes(bytes, flush: true);

    _ref.read(databaseRevisionProvider.notifier).bump();
  }
}

final backupServiceProvider = Provider<DatabaseBackupService>((ref) {
  return DatabaseBackupService(ref);
});
