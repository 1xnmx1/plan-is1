import 'models.dart';

/// Liczy tygodnie semestru.
///
/// Zasada: numer tygodnia danego dnia to numer kolejnego wystąpienia tego dnia
/// tygodnia od startu semestru, z pominięciem przerw i dni wolnych.
/// Przy starcie w czwartek 1.10.2026: czw 1.10 i pt 2.10 to T1,
/// pn 5.10 – śr 7.10 też T1, a czw 8.10 to T2.
class WeekCalendar {
  WeekCalendar(this.semester);

  final Semester semester;

  bool isOff(DateTime day) {
    final d = dateOnly(day);
    for (final off in semester.daysOff) {
      if (dateOnly(off) == d) return true;
    }
    for (final (a, b) in semester.breaks) {
      if (!d.isBefore(dateOnly(a)) && !d.isAfter(dateOnly(b))) return true;
    }
    return false;
  }

  /// Numer tygodnia (T) dla dnia albo null, gdy dzień jest przed startem,
  /// po końcu semestru lub wolny.
  int? weekOf(DateTime day) {
    final d = dateOnly(day);
    final start = dateOnly(semester.start);
    if (d.isBefore(start)) return null;
    if (semester.end != null && d.isAfter(dateOnly(semester.end!))) return null;
    if (isOff(d)) return null;
    // pierwsze wystąpienie tego dnia tygodnia od startu
    final first = DateTime(start.year, start.month, start.day + (d.weekday - start.weekday) % 7);
    var n = 0;
    for (var x = first; !x.isAfter(d); x = DateTime(x.year, x.month, x.day + 7)) {
      if (!isOff(x)) n++;
    }
    return n;
  }

  /// Czy zajęcia odbywają się w podanym dniu.
  LessonStatus statusOn(Lesson lesson, DateTime day) {
    if (lesson.day != day.weekday - 1) return LessonStatus.notToday;
    final w = weekOf(day);
    if (w == null) return LessonStatus.off;
    if (lesson.until != null && dateOnly(day).isAfter(dateOnly(lesson.until!))) {
      return LessonStatus.outsideWeeks;
    }
    final r = lesson.weeks;
    if (r == null) return LessonStatus.held;
    if (!r.contains(w)) return LessonStatus.outsideWeeks;
    if (r.isUncertain(w) && lesson.until == null) return LessonStatus.uncertain;
    return LessonStatus.held;
  }
}

enum LessonStatus {
  /// Odbywa się.
  held,

  /// Ostatni, niepełny tydzień zakresu (np. 8. przy „T1 - T7.5”).
  uncertain,

  /// Ten tydzień jest poza zakresem tygodni zajęć.
  outsideWeeks,

  /// Dzień wolny, przerwa albo poza semestrem.
  off,

  /// Zajęcia są w inny dzień tygodnia.
  notToday;

  bool get visible => this == held || this == uncertain;
}

/// Poniedziałek tygodnia kalendarzowego, w którym leży [d].
DateTime mondayOf(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));

/// Dzień przesunięty o [n] dni kalendarzowych (bezpieczne przy zmianie czasu).
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);
