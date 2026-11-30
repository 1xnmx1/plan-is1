// Model danych planu (format schema 2). Czysty Dart, bez Fluttera,
// żeby dało się go używać w narzędziach CLI i testach.

enum LessonType {
  lecture('Wykład', 'W'),
  exercises('Ćwiczenia', 'Ćw'),
  lab('Laboratorium', 'Lab'),
  seminar('Seminarium', 'Sem'),
  project('Projekt', 'Proj'),
  other('Zajęcia', '');

  const LessonType(this.label, this.short);
  final String label;
  final String short;

  static LessonType fromSource(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'wykład':
      case 'wyklad':
      case 'lecture':
        return LessonType.lecture;
      case 'ćw':
      case 'cw':
      case 'ćwiczenia':
      case 'exercises':
        return LessonType.exercises;
      case 'lab':
      case 'laboratorium':
        return LessonType.lab;
      case 'sem':
      case 'seminarium':
      case 'seminar':
        return LessonType.seminar;
      case 'proj':
      case 'projekt':
      case 'project':
        return LessonType.project;
      default:
        return LessonType.other;
    }
  }

  static LessonType byName(String name) =>
      LessonType.values.firstWhere((t) => t.name == name, orElse: () => LessonType.other);
}

/// Zakres tygodni semestru, w których odbywają się zajęcia.
/// `null` w [Lesson.weeks] oznacza: co tydzień przez cały semestr.
class WeekRange {
  const WeekRange({required this.from, required this.to, this.lastPartial = false, this.count});

  /// Pierwszy tydzień (T1 = 1).
  final int from;

  /// Ostatni tydzień włącznie. Przy „T1 - T7.5” to 8, a [lastPartial] = true.
  final int to;

  /// Ostatni tydzień jest niepełny: zajęcia mogą się w nim nie odbyć.
  final bool lastPartial;

  /// Liczba spotkań, jeśli plan ją podaje, np. „(6x)”.
  final int? count;

  static final _re = RegExp(r'^T\s*(\d+(?:[.,]5)?)(?:\s*-\s*T\s*(\d+(?:[.,]5)?))?\s*(?:\((\d+)\s*x\))?$', caseSensitive: false);

  /// Czyta zapis z planu uczelni: „T1 - T9”, „T1 - T7.5”, „T10 - T15 (6x)”, „T13”.
  static WeekRange? tryParse(String raw) {
    final m = _re.firstMatch(raw.trim());
    if (m == null) return null;
    double n(String s) => double.parse(s.replaceAll(',', '.'));
    final a = n(m[1]!);
    final b = m[2] == null ? a : n(m[2]!);
    final partial = b != b.floorToDouble();
    return WeekRange(
      from: a.floor(),
      to: partial ? b.floor() + 1 : b.toInt(),
      lastPartial: partial,
      count: m[3] == null ? null : int.parse(m[3]!),
    );
  }

  bool contains(int week) => week >= from && week <= to;
  bool isUncertain(int week) => lastPartial && week == to;

  Map<String, dynamic> toJson() => {
        'from': from,
        'to': to,
        if (lastPartial) 'lastPartial': true,
        if (count != null) 'count': count,
      };

  factory WeekRange.fromJson(Map<String, dynamic> j) => WeekRange(
        from: j['from'] as int,
        to: j['to'] as int,
        lastPartial: j['lastPartial'] == true,
        count: j['count'] as int?,
      );
}

/// Pojedyncze zajęcia w tygodniowym rozkładzie grupy.
class Lesson {
  const Lesson({
    required this.day,
    required this.start,
    required this.end,
    required this.subject,
    required this.type,
    required this.room,
    this.teachers = const [],
    this.weeks,
    this.weeksLabel,
    this.until,
  });

  /// 0 = poniedziałek … 6 = niedziela.
  final int day;

  /// Minuty od północy.
  final int start;
  final int end;
  final String subject;
  final LessonType type;
  final String room;
  final List<String> teachers;
  final WeekRange? weeks;

  /// Oryginalny zapis tygodni z planu, do wyświetlenia („tyg. 1–9”).
  final String? weeksLabel;

  /// Dokładna data ostatnich zajęć, jeśli opiekun ją wpisał (rozstrzyga „T7.5”).
  final DateTime? until;

  int get duration => end - start;

  Map<String, dynamic> toJson(Map<String, int> subjectIndex) => {
        'day': day,
        'start': formatHm(start),
        'end': formatHm(end),
        'subject': subjectIndex[subject],
        'type': type.name,
        'room': room,
        if (teachers.isNotEmpty) 'teachers': teachers,
        if (weeks != null) 'weeks': weeks!.toJson(),
        if (weeksLabel != null) 'weeksLabel': weeksLabel,
        if (until != null) 'until': formatDate(until!),
      };

  factory Lesson.fromJson(Map<String, dynamic> j, List<String> subjects) => Lesson(
        day: j['day'] as int,
        start: parseHm(j['start'] as String),
        end: parseHm(j['end'] as String),
        subject: subjects[j['subject'] as int],
        type: LessonType.byName(j['type'] as String),
        room: (j['room'] as String?) ?? '',
        teachers: ((j['teachers'] as List?) ?? const []).cast<String>(),
        weeks: j['weeks'] == null ? null : WeekRange.fromJson((j['weeks'] as Map).cast<String, dynamic>()),
        weeksLabel: j['weeksLabel'] as String?,
        until: j['until'] == null ? null : parseDate(j['until'] as String),
      );

  Lesson copyWith({DateTime? until, bool clearUntil = false}) => Lesson(
        day: day,
        start: start,
        end: end,
        subject: subject,
        type: type,
        room: room,
        teachers: teachers,
        weeks: weeks,
        weeksLabel: weeksLabel,
        until: clearUntil ? null : (until ?? this.until),
      );
}

class Group {
  const Group({required this.id, required this.semester, this.track, required this.lessons});

  /// Nazwa jak w oficjalnym planie, np. „1-3-1”, „BD 5-1”, „GKM 5”.
  final String id;
  final int semester;

  /// Specjalność (BD, IO …) albo null.
  final String? track;
  final List<Lesson> lessons;

  int get year => (semester + 1) ~/ 2;

  /// Nazwa „rodziny” grup do grupowania w wyborze: „1-3-1” → „1-3”, „BD 5-1” → „BD 5”.
  String get family {
    final i = id.lastIndexOf('-');
    return i > 0 ? id.substring(0, i) : id;
  }

  /// Uproszczona forma do wyszukiwania: „1-3-1” → „131”, „BD 5-1” → „bd51”.
  String get searchKey => normalizeKey(id);
}

class Semester {
  const Semester({required this.start, this.end, this.breaks = const [], this.daysOff = const []});

  /// Pierwszy dzień zajęć (T1).
  final DateTime start;
  final DateTime? end;

  /// Przerwy (np. świąteczna) jako pary [od, do] włącznie.
  final List<(DateTime, DateTime)> breaks;

  /// Pojedyncze dni wolne.
  final List<DateTime> daysOff;

  Map<String, dynamic> toJson() => {
        'start': formatDate(start),
        if (end != null) 'end': formatDate(end!),
        'breaks': [for (final b in breaks) [formatDate(b.$1), formatDate(b.$2)]],
        'daysOff': [for (final d in daysOff) formatDate(d)],
      };

  factory Semester.fromJson(Map<String, dynamic> j) => Semester(
        start: parseDate(j['start'] as String),
        end: j['end'] == null ? null : parseDate(j['end'] as String),
        breaks: [
          for (final b in (j['breaks'] as List?) ?? const [])
            (parseDate((b as List)[0] as String), parseDate(b[1] as String)),
        ],
        daysOff: [for (final d in (j['daysOff'] as List?) ?? const []) parseDate(d as String)],
      );

  Semester copyWith({DateTime? start, List<(DateTime, DateTime)>? breaks, List<DateTime>? daysOff}) => Semester(
        start: start ?? this.start,
        end: end,
        breaks: breaks ?? this.breaks,
        daysOff: daysOff ?? this.daysOff,
      );
}

class Plan {
  const Plan({
    required this.programName,
    required this.semester,
    required this.groups,
    this.version = 0,
    this.sourceTitle,
    this.updated,
  });

  final String programName;
  final Semester semester;
  final List<Group> groups;
  final int version;
  final String? sourceTitle;
  final DateTime? updated;

  static const schema = 2;

  Group? group(String id) {
    for (final g in groups) {
      if (g.id == id) return g;
    }
    return null;
  }

  List<int> get years => {for (final g in groups) g.year}.toList()..sort();

  int get lessonCount => groups.fold(0, (a, g) => a + g.lessons.length);

  Map<String, dynamic> toJson() {
    final subjects = <String>[];
    final index = <String, int>{};
    for (final g in groups) {
      for (final l in g.lessons) {
        index.putIfAbsent(l.subject, () {
          subjects.add(l.subject);
          return subjects.length - 1;
        });
      }
    }
    return {
      'schema': schema,
      'version': version,
      'program': programName,
      if (sourceTitle != null) 'source': sourceTitle,
      if (updated != null) 'updated': updated!.toUtc().toIso8601String(),
      'semester': semester.toJson(),
      'subjects': subjects,
      'groups': [
        for (final g in groups)
          {
            'id': g.id,
            'semester': g.semester,
            if (g.track != null) 'track': g.track,
            'lessons': [for (final l in g.lessons) l.toJson(index)],
          },
      ],
    };
  }

  factory Plan.fromJson(Map<String, dynamic> j) {
    if (j['schema'] != schema) {
      throw FormatException('Nieobsługiwana wersja formatu planu: ${j['schema']}');
    }
    final subjects = (j['subjects'] as List).cast<String>();
    return Plan(
      programName: j['program'] as String,
      version: (j['version'] as int?) ?? 0,
      sourceTitle: j['source'] as String?,
      updated: j['updated'] == null ? null : DateTime.parse(j['updated'] as String),
      semester: Semester.fromJson((j['semester'] as Map).cast<String, dynamic>()),
      groups: [
        for (final g in (j['groups'] as List).cast<Map>())
          Group(
            id: g['id'] as String,
            semester: g['semester'] as int,
            track: g['track'] as String?,
            lessons: [
              for (final l in (g['lessons'] as List).cast<Map>())
                Lesson.fromJson(l.cast<String, dynamic>(), subjects),
            ],
          ),
      ],
    );
  }

  Plan copyWith({Semester? semester, List<Group>? groups, int? version, String? programName, DateTime? updated}) => Plan(
        programName: programName ?? this.programName,
        semester: semester ?? this.semester,
        groups: groups ?? this.groups,
        version: version ?? this.version,
        sourceTitle: sourceTitle,
        updated: updated ?? this.updated,
      );
}

// ---------- pomocnicze ----------

int parseHm(String s) {
  final p = s.trim().split(':');
  return int.parse(p[0]) * 60 + int.parse(p[1]);
}

String formatHm(int m) => '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}';

DateTime parseDate(String s) {
  final p = s.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

String formatDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String normalizeKey(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9ąćęłńóśźż]'), '');
