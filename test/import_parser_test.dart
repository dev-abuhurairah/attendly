import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:attendly/core/utils/import_parser.dart';

void main() {
  test('parses CSV with headers and skips duplicates', () {
    const csv = '''
Roll No,Student Name
2026-CS-01,Ayesha Khan
2026-CS-02,Bilal Ahmed
2026-CS-01,Duplicate Row
,Missing Roll
''';
    final bytes = Uint8List.fromList(utf8.encode(csv));
    final result = StudentImportParser.parseBytes(
      bytes: bytes,
      extension: 'csv',
    );

    expect(result.rows.length, 2);
    expect(result.rows[0].rollNo, '2026-CS-01');
    expect(result.rows[0].name, 'Ayesha Khan');
    expect(result.rows[1].rollNo, '2026-CS-02');
    expect(result.skippedCount, 2);
  });

  test('parses headerless CSV with roll in col 0 and name in col 1', () {
    const csv = '101,Sara Ali\n102,"Zain, M."\n';
    final bytes = Uint8List.fromList(utf8.encode(csv));
    final result = StudentImportParser.parseBytes(
      bytes: bytes,
      extension: 'csv',
    );

    expect(result.rows.length, 2);
    expect(result.rows[1].name, 'Zain, M.');
  });
}
