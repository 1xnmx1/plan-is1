// Konwerter planu z xlsx do formatu quad (schema 2).
// Użycie: dart run tool/xlsx_to_json.dart plan.xlsx "Informatyka stosowana" 2026-10-01 [wynik.json]
import 'dart:convert';
import 'dart:io';

import 'package:quad/core/models.dart';
import 'package:quad/core/xlsx_parser.dart';

void main(List<String> args) {
  if (args.length < 3) {
    stderr.writeln('Użycie: dart run tool/xlsx_to_json.dart plan.xlsx "Nazwa kierunku" RRRR-MM-DD [wynik.json]');
    exit(64);
  }
  final r = XlsxPlanParser.parse(File(args[0]).readAsBytesSync(), programName: args[1], semesterStart: parseDate(args[2]));
  for (final w in r.warnings) {
    stderr.writeln('uwaga: $w');
  }
  final json = const JsonEncoder.withIndent(' ').convert(r.plan.toJson());
  if (args.length > 3) {
    File(args[3]).writeAsStringSync(json);
  } else {
    stdout.writeln(json);
  }
  stderr.writeln('OK: ${r.plan.groups.length} grup, ${r.plan.lessonCount} zajęć.');
}
