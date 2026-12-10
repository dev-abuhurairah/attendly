# Attendly

An offline-first Android attendance app built with Flutter for university teachers and class representatives (CRs).

## Highlights

- **100% Offline**: No login, no ads, and no `INTERNET` permission in the Android manifest.
- **Fast Attendance Taking**: Tap any student row to cycle `Present → Absent → Leave` with haptic feedback, live counters, and a one-tap **Mark all present** action.
- **Sections & Semesters**: Manage multiple semesters and sections (e.g., `BSCS-A`) with unique roll numbers per section.
- **Bulk Student Import**: Import student rosters directly from `.csv`, `.xlsx`, or `.xls` files.
- **Past Lecture Editing**: Review and update any previously recorded lecture.
- **Reports & Statistics**: Single-lecture, single-subject, and full-semester cumulative reports with animated donut/bar charts and configurable low-attendance threshold highlighting.
- **Export & Share**: Export any report as **PDF** (with header, table, and page numbers), **Excel (`.xlsx`)**, or **PNG** image.
- **Security & Backups**: Optional fingerprint / device PIN / app PIN lock via `local_auth`, plus `.sqlite` database export and restore.

## Project Structure

```text
lib/
├── core/
│   ├── theme/          # Material 3 light & dark themes + bundled Poppins typography
│   └── utils/          # Motion timings, formatters, CSV/Excel import parser
├── data/
│   ├── db/             # Drift SQLite schema, queries, and migrations
│   ├── models/         # Report and attendance domain models
│   └── providers/      # Riverpod database, settings, and backup providers
├── features/
│   ├── attendance/     # Take/edit attendance and past lectures list
│   ├── home/           # Semesters and sections dashboard
│   ├── reports/        # Charts, PDF/Excel/PNG export, and report detail views
│   ├── section/        # Section tabs (Subjects, Students, Reports)
│   └── settings/       # Theme, threshold, app lock gate, and DB backup/restore
└── widgets/            # Shimmer skeletons, empty states, animated counters & checkmark
```

## Build Steps

### Prerequisites

- Flutter SDK (latest stable, Dart SDK `>= 3.7.0`)
- Java 17 (JDK 17)
- Android SDK (API 21+ target)

### Local Build

1. Install packages:
   ```bash
   flutter pub get
   ```
2. Generate Drift database code:
   ```bash
   dart run build_runner build --delete-conflicting-outputs
   ```
3. Analyze and run tests:
   ```bash
   flutter analyze
   flutter test
   ```
4. Build the release APK:
   ```bash
   flutter build apk --release
   ```
   The generated APK is located at `build/app/outputs/apk/release/app-release.apk`.

### CI / GitHub Actions

Pushing to `main` triggers [`.github/workflows/build.yml`](.github/workflows/build.yml), which sets up Java 17 and Flutter stable, runs `flutter pub get`, Drift codegen, `flutter analyze`, `flutter test`, builds the release APK, and uploads `attendly-release-apk` as a workflow artifact.
