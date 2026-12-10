import 'dart:convert';
import 'dart:typed_data';
import 'package:excel/excel.dart';

class ImportedStudentRow {
  const ImportedStudentRow({
    required this.rollNo,
    required this.name,
  });

  final String rollNo;
  final String name;
}

class StudentImportResult {
  const StudentImportResult({
    required this.rows,
    required this.skippedCount,
  });

  final List<ImportedStudentRow> rows;
  final int skippedCount;
}

/// Parses CSV or Excel (.xlsx/.xls) bytes into unique student rows.
class StudentImportParser {
  StudentImportParser._();

  static StudentImportResult parseBytes({
    required Uint8List bytes,
    required String extension,
  }) {
    final ext = extension.toLowerCase().replaceAll('.', '');
    if (ext == 'csv' || ext == 'txt') {
      return _parseCsv(utf8.decode(bytes, allowMalformed: true));
    }
    if (ext == 'xlsx' || ext == 'xls') {
      return _parseExcel(bytes);
    }
    throw FormatException('Unsupported file format: .$ext');
  }

  static StudentImportResult _parseCsv(String content) {
    final lines = const LineSplitter().convert(content);
    final rawTable = <List<String>>[];
    for (final line in lines) {
      if (line.trim().isEmpty) continue;
      rawTable.add(_splitCsvLine(line));
    }
    return _extractRows(rawTable);
  }

  static List<String> _splitCsvLine(String line) {
    final result = <String>[];
    final current = StringBuffer();
    var inQuotes = false;

    for (var i = 0; i < line.length; i++) {
      final char = line[i];
      if (char == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          current.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (char == ',' && !inQuotes) {
        result.add(current.toString().trim());
        current.clear();
      } else {
        current.write(char);
      }
    }
    result.add(current.toString().trim());
    return result;
  }

  static StudentImportResult _parseExcel(Uint8List bytes) {
    final excel = Excel.decodeBytes(bytes);
    if (excel.tables.isEmpty) {
      return const StudentImportResult(rows: [], skippedCount: 0);
    }
    final sheet = excel.tables.values.first;
    final rawTable = <List<String>>[];
    for (final row in sheet.rows) {
      final values = row.map((cell) => _cellToString(cell?.value)).toList();
      if (values.every((v) => v.isEmpty)) continue;
      rawTable.add(values);
    }
    return _extractRows(rawTable);
  }

  static String _textSpanToString(TextSpan span) {
    final buf = StringBuffer();
    if (span.text != null) buf.write(span.text);
    final children = span.children;
    if (children != null) {
      for (final child in children) {
        buf.write(_textSpanToString(child));
      }
    }
    return buf.toString();
  }

  static String _cellToString(CellValue? value) {
    return switch (value) {
      null => '',
      TextCellValue() => _textSpanToString(value.value).trim(),
      IntCellValue() => value.value.toString(),
      DoubleCellValue() => value.value % 1 == 0
          ? value.value.toInt().toString()
          : value.value.toString(),
      BoolCellValue() => value.value.toString(),
      FormulaCellValue() => value.formula,
      DateCellValue() =>
        '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}',
      TimeCellValue() => '${value.hour}:${value.minute}',
      DateTimeCellValue() => value.asDateTimeLocal().toIso8601String(),
    };
  }

  static StudentImportResult _extractRows(List<List<String>> table) {
    if (table.isEmpty) {
      return const StudentImportResult(rows: [], skippedCount: 0);
    }

    var rollCol = 0;
    var nameCol = 1;
    var startIndex = 0;

    final firstRow = table.first.map((e) => e.toLowerCase().trim()).toList();
    final detectedRoll = firstRow.indexWhere(
      (h) => h.contains('roll') || h.contains('reg') || h == 'id',
    );
    final detectedName = firstRow.indexWhere(
      (h) => h.contains('name') || h.contains('student'),
    );

    if (detectedRoll != -1 || detectedName != -1) {
      if (detectedRoll != -1) rollCol = detectedRoll;
      if (detectedName != -1) {
        nameCol = detectedName;
      } else {
        nameCol = rollCol == 0 ? 1 : 0;
      }
      startIndex = 1;
    }

    final rows = <ImportedStudentRow>[];
    final seenRolls = <String>{};
    var skipped = 0;

    for (var i = startIndex; i < table.length; i++) {
      final cols = table[i];
      if (cols.length <= rollCol || cols.length <= nameCol) {
        skipped++;
        continue;
      }
      final roll = cols[rollCol].trim();
      final name = cols[nameCol].trim();
      if (roll.isEmpty || name.isEmpty) {
        skipped++;
        continue;
      }
      final key = roll.toLowerCase();
      if (seenRolls.contains(key)) {
        skipped++;
        continue;
      }
      seenRolls.add(key);
      rows.add(ImportedStudentRow(rollNo: roll, name: name));
    }

    return StudentImportResult(rows: rows, skippedCount: skipped);
  }
}
