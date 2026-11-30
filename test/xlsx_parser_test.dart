import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quad/core/models.dart';
import 'package:quad/core/xlsx_parser.dart';

/// Buduje mały plik w układzie eksportu z systemu uczelni.
Uint8List sample() {
  final x = Excel.createExcel();
  final s = x['IS1 Sem1 IS1 1-3-1'];
  void put(String a, String v) => s.cell(CellIndex.indexByString(a)).value = TextCellValue(v);
  put('A1', 'Plan od poniedziałku 5 października 2026');
  put('A4', 'Poniedziałek');
  put('B4', 'IS1 W07-02999-00 Wykład 1\nAlgorytmika i podstawy programowania');
  put('B6', '8:00 - 10:05\nT1 - T9\nBudynek A / 101 (15)\nKowalski, Jan dr inż.');
  put('A10', 'Wtorek');
  put('E10', 'Organizacja 72 00 0003 25 Sem 1\nSeminaria naukowe');
  put('E12', '8:15 - 9:45\nOn-line (15)');
  put('C10', 'IS1 W07-03000-00 Proj 1\nProjekt zespołowy');
  put('C12', '12:30 - 14:00\nT1 - T7.5\nBudynek B / 202 (15)\nTestowa, Ewa dr\nKowal, Jan mgr inż.');
  final o = x['IS1 Sem5 IS1 BD 5-1'];
  o.cell(CellIndex.indexByString('A4')).value = TextCellValue('Piątek');
  o.cell(CellIndex.indexByString('B4')).value = TextCellValue('X Lab 2\nBazy danych');
  o.cell(CellIndex.indexByString('B6')).value = TextCellValue('10:00 - 11:30\nT10 - T15 (6x)\nCTI B19 / 104 (16)');
  x.delete('Sheet1');
  return Uint8List.fromList(x.encode()!);
}

void main() {
  test('czyta grupy, zajęcia, tygodnie i prowadzących', () {
    final r = XlsxPlanParser.parse(sample(), programName: 'IS', semesterStart: DateTime(2026, 10, 1));
    expect(r.warnings, isEmpty);
    expect(r.programPrefix, 'IS1');
    expect(r.plan.groups.map((g) => g.id), ['1-3-1', 'BD 5-1']);
    final g = r.plan.group('1-3-1')!;
    expect(g.year, 1);
    expect(g.lessons.length, 3);
    final first = g.lessons.first;
    expect(first.subject, 'Algorytmika i podstawy programowania');
    expect(first.type, LessonType.lecture);
    expect(first.room, 'Budynek A / 101');
    expect(first.teachers, ['dr inż. Jan Kowalski']);
    expect(first.weeks!.to, 9);
    final proj = g.lessons.firstWhere((l) => l.type == LessonType.project);
    expect(proj.weeks!.lastPartial, isTrue);
    expect(proj.teachers, ['dr Ewa Testowa', 'mgr inż. Jan Kowal']);
    final bd = r.plan.group('BD 5-1')!;
    expect((bd.track, bd.year, bd.semester), ('BD', 3, 5));
    expect(bd.lessons.single.weeks!.count, 6);
  });

  test('plan przechodzi przez JSON bez strat', () {
    final plan = XlsxPlanParser.parse(sample(), programName: 'IS', semesterStart: DateTime(2026, 10, 1)).plan;
    final back = Plan.fromJson(jsonDecode(jsonEncode(plan.toJson())) as Map<String, dynamic>);
    expect(jsonEncode(back.toJson()), jsonEncode(plan.toJson()));
  });

  // Prawdziwy plik kierunku (nie trzymamy go w repo):
  // QUAD_XLSX=/ścieżka/plan.xlsx flutter test
  final real = Platform.environment['QUAD_XLSX'];
  test('pełny plan IS: 49 grup, 782 zajęcia', () {
    final r = XlsxPlanParser.parse(File(real!).readAsBytesSync(), programName: 'IS', semesterStart: DateTime(2026, 10, 1));
    expect(r.warnings, isEmpty);
    expect(r.plan.groups.length, 49);
    expect(r.plan.lessonCount, 782);
    expect(r.plan.group('1-3-1')!.lessons.length, 15);
  }, skip: real == null ? 'ustaw QUAD_XLSX, żeby sprawdzić prawdziwy plik' : false);
}
