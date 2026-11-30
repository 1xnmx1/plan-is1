import 'models.dart';
import 'week_calendar.dart';

/// Zajęcia w konkretnym dniu, z ich statusem.
class DayEntry {
  DayEntry(this.lesson, this.date, this.status);
  final Lesson lesson;
  final DateTime date;
  final LessonStatus status;

  DateTime get startsAt => DateTime(date.year, date.month, date.day).add(Duration(minutes: lesson.start));
  DateTime get endsAt => DateTime(date.year, date.month, date.day).add(Duration(minutes: lesson.end));
}

class Schedule {
  Schedule(this.plan, this.group) : calendar = WeekCalendar(plan.semester);

  final Plan plan;
  final Group group;
  final WeekCalendar calendar;

  /// Wszystkie zajęcia z tego dnia tygodnia, także te poza zakresem tygodni
  /// (UI może je pokazać wyszarzone).
  List<DayEntry> day(DateTime date) => [
        for (final l in group.lessons)
          if (l.day == date.weekday - 1) DayEntry(l, dateOnly(date), calendar.statusOn(l, date)),
      ];

  /// Zajęcia, które się odbywają (lub mogą się odbyć) w danym dniu.
  List<DayEntry> heldOn(DateTime date) => day(date).where((e) => e.status.visible).toList();

  /// Czy grupa ma w tym tygodniu zajęcia w sobotę lub niedzielę.
  bool hasWeekend() => group.lessons.any((l) => l.day >= 5);

  /// Trwające zajęcia.
  DayEntry? current(DateTime now) {
    for (final e in heldOn(now)) {
      if (!now.isBefore(e.startsAt) && now.isBefore(e.endsAt)) return e;
    }
    return null;
  }

  /// Najbliższe zajęcia po [now] (szuka do 14 dni naprzód).
  DayEntry? next(DateTime now) {
    for (var i = 0; i < 14; i++) {
      final d = addDays(dateOnly(now), i);
      for (final e in heldOn(d)) {
        if (e.startsAt.isAfter(now)) return e;
      }
    }
    return null;
  }

  /// Wszystkie odbywające się zajęcia w przedziale dni (do powiadomień).
  Iterable<DayEntry> upcoming(DateTime from, int days) sync* {
    for (var i = 0; i < days; i++) {
      final d = addDays(dateOnly(from), i);
      for (final e in heldOn(d)) {
        if (e.startsAt.isAfter(from)) yield e;
      }
    }
  }
}

String durationLabel(int minutes) {
  final h = minutes ~/ 60, m = minutes % 60;
  return [if (h > 0) '$h h', if (m > 0) '$m min'].join(' ');
}
