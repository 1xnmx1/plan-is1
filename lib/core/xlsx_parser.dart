import 'dart:typed_data';

import 'package:excel/excel.dart';

import 'models.dart';

/// Wynik wczytania pliku xlsx: plan + ostrzeżenia dla opiekuna.
class ParseResult {
  ParseResult(this.plan, this.warnings, this.programPrefix);
  final Plan plan;
  final List<String> warnings;

  /// Skrót kierunku z nazw arkuszy, np. „IS1”. Przydaje się jako prefiks kodu.
  final String? programPrefix;
}

/// Czyta eksport planu zajęć z systemu uczelni: jeden arkusz na grupę,
/// w kolumnie A dni tygodnia, każde zajęcia to dwie komórki:
/// nagłówek („IS1 W07-02999-00 Wykład 1\nAlgorytmika…”) i dwa wiersze niżej
/// szczegóły („8:00 - 10:05\nT1 - T9\nBudynek A / 101 (15)\nKowalski, Jan dr inż.”).
class XlsxPlanParser {
  static const _days = ['poniedziałek', 'wtorek', 'środa', 'czwartek', 'piątek', 'sobota', 'niedziela'];
  static final _time = RegExp(r'^(\d{1,2}:\d{2})\s*-\s*(\d{1,2}:\d{2})$');
  static final _sheet = RegExp(r'^(\S+)\s+Sem(\d+)\s+(?:\S+\s+)?(.+)$');
  static final _capacity = RegExp(r'\s*\(\d+\)\s*$');

  static ParseResult parse(
    Uint8List bytes, {
    required String programName,
    required DateTime semesterStart,
  }) {
    final excel = Excel.decodeBytes(bytes);
    final warnings = <String>[];
    final groups = <Group>[];
    String? title;
    String? prefix;

    for (final name in excel.tables.keys) {
      final sheet = excel.tables[name]!;
      final m = _sheet.firstMatch(name.trim());
      if (m == null) {
        warnings.add('Pominięto arkusz „$name”: nazwa nie wygląda jak grupa (np. „IS1 Sem1 IS1 1-3-1”).');
        continue;
      }
      prefix ??= m[1];
      final semester = int.parse(m[2]!);
      final id = m[3]!.trim();
      final track = RegExp(r'^([A-Za-zĄĆĘŁŃÓŚŹŻąćęłńóśźż]+)\s').firstMatch(id)?[1];

      // siatka wartości tekstowych
      final grid = <int, Map<int, String>>{};
      for (final row in sheet.rows) {
        for (final cell in row) {
          if (cell == null) continue;
          final v = _text(cell.value);
          if (v == null || v.trim().isEmpty) continue;
          (grid[cell.rowIndex] ??= {})[cell.columnIndex] = v.trim();
        }
      }
      title ??= grid[0]?[0];

      // wiersze z nazwami dni
      final dayRows = <int, int>{};
      grid.forEach((r, cols) {
        final v = cols[0]?.toLowerCase();
        final d = v == null ? -1 : _days.indexOf(v);
        if (d >= 0) dayRows[r] = d;
      });
      if (dayRows.isEmpty) {
        warnings.add('Grupa $id: nie znaleziono nazw dni w kolumnie A.');
        continue;
      }
      final dayStarts = dayRows.keys.toList()..sort();
      int dayOf(int row) {
        var d = -1;
        for (final r in dayStarts) {
          if (r <= row) d = dayRows[r]!;
        }
        return d;
      }

      final lessons = <Lesson>[];
      final rows = grid.keys.toList()..sort();
      for (final r in rows) {
        final cols = grid[r]!.keys.toList()..sort();
        for (final c in cols) {
          if (c == 0) continue;
          final text = grid[r]![c]!;
          final lines = text.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
          final tm = _time.firstMatch(lines.first);
          if (tm == null) continue; // to nagłówek albo inna komórka
          final day = dayOf(r);
          final cell = _addr(r, c);
          if (day < 0) {
            warnings.add('Grupa $id, $cell: zajęcia poza blokiem dnia.');
            continue;
          }
          final header = grid[r - 2]?[c] ?? grid[r - 1]?[c];
          if (header == null) {
            warnings.add('Grupa $id, $cell: brak nagłówka z nazwą przedmiotu.');
            continue;
          }
          final h = header.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
          final subject = h.length > 1 ? h.sublist(1).join(' ') : h.first;
          final words = h.first.split(RegExp(r'\s+'));
          final typeWord = words.length >= 2 ? words[words.length - 2] : '';
          final type = LessonType.fromSource(typeWord);
          if (type == LessonType.other) {
            warnings.add('Grupa $id, $cell: nieznany typ zajęć „$typeWord”.');
          }

          var rest = lines.sublist(1);
          WeekRange? weeks;
          String? weeksLabel;
          if (rest.isNotEmpty && RegExp(r'^T\s*\d').hasMatch(rest.first)) {
            weeksLabel = rest.first;
            weeks = WeekRange.tryParse(weeksLabel);
            if (weeks == null) {
              warnings.add('Grupa $id, $cell: nie rozumiem zapisu tygodni „$weeksLabel”, zajęcia będą pokazywane co tydzień.');
            }
            rest = rest.sublist(1);
          }
          final room = rest.isEmpty ? '' : rest.first.replaceFirst(_capacity, '');
          final teachers = rest.length > 1 ? rest.sublist(1).map(_teacher).toList() : <String>[];

          lessons.add(Lesson(
            day: day,
            start: parseHm(tm[1]!),
            end: parseHm(tm[2]!),
            subject: subject,
            type: type,
            room: room,
            teachers: teachers,
            weeks: weeks,
            weeksLabel: weeksLabel,
          ));
        }
      }
      lessons.sort((a, b) => a.day != b.day ? a.day - b.day : a.start - b.start);
      if (lessons.isEmpty) warnings.add('Grupa $id: brak zajęć.');
      groups.add(Group(id: id, semester: semester, track: track, lessons: lessons));
    }

    groups.sort(_compareGroups);
    final plan = Plan(
      programName: programName,
      semester: Semester(start: semesterStart),
      groups: groups,
      sourceTitle: title,
      updated: DateTime.now(),
    );
    return ParseResult(plan, warnings, prefix);
  }

  /// „Kowalski, Jan dr inż.” → „dr inż. Jan Kowalski”.
  static String _teacher(String raw) {
    final m = RegExp(r'^([^,]+),\s*(\S+)\s*(.*)$').firstMatch(raw);
    if (m == null) return raw;
    final title = m[3]!.trim();
    return [if (title.isNotEmpty) title, m[2], m[1]].join(' ');
  }

  static String? _text(CellValue? v) => switch (v) {
        null => null,
        TextCellValue() => v.value.toString(),
        _ => v.toString(),
      };

  static String _addr(int r, int c) {
    var s = '';
    var n = c + 1;
    while (n > 0) {
      final m = (n - 1) % 26;
      s = String.fromCharCode(65 + m) + s;
      n = (n - 1) ~/ 26;
    }
    return '$s${r + 1}';
  }

  static int _compareGroups(Group a, Group b) {
    if (a.semester != b.semester) return a.semester - b.semester;
    final ta = a.track ?? '', tb = b.track ?? '';
    if (ta != tb) return ta.compareTo(tb);
    final na = RegExp(r'\d+').allMatches(a.id).map((m) => int.parse(m[0]!)).toList();
    final nb = RegExp(r'\d+').allMatches(b.id).map((m) => int.parse(m[0]!)).toList();
    for (var i = 0; i < na.length && i < nb.length; i++) {
      if (na[i] != nb[i]) return na[i] - nb[i];
    }
    return a.id.compareTo(b.id);
  }
}
