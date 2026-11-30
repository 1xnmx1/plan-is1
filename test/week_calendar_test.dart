import 'package:flutter_test/flutter_test.dart';
import 'package:quad/core/models.dart';
import 'package:quad/core/week_calendar.dart';

void main() {
  final cal = WeekCalendar(Semester(
    start: DateTime(2026, 10, 1),
    breaks: [(DateTime(2026, 12, 22), DateTime(2027, 1, 6))],
    daysOff: [DateTime(2026, 11, 11)],
  ));

  test('tydzień trwa od czwartku do środy', () {
    expect(cal.weekOf(DateTime(2026, 9, 30)), isNull);
    expect(cal.weekOf(DateTime(2026, 10, 1)), 1); // czw
    expect(cal.weekOf(DateTime(2026, 10, 2)), 1); // pt
    expect(cal.weekOf(DateTime(2026, 10, 5)), 1); // pn
    expect(cal.weekOf(DateTime(2026, 10, 7)), 1); // śr
    expect(cal.weekOf(DateTime(2026, 10, 8)), 2); // czw
    expect(cal.weekOf(DateTime(2026, 10, 12)), 2); // pn
  });

  test('dni wolne i przerwy nie liczą się do tygodni', () {
    // 11.11.2026 to środa: wolne, a kolejna środa jest o jeden tydzień „krótsza”
    expect(cal.weekOf(DateTime(2026, 11, 4)), 5);
    expect(cal.weekOf(DateTime(2026, 11, 11)), isNull);
    expect(cal.weekOf(DateTime(2026, 11, 18)), 6);
    expect(cal.weekOf(DateTime(2026, 11, 19)), 8); // czwartek bez dni wolnych
    expect(cal.weekOf(DateTime(2026, 12, 23)), isNull);
    expect(cal.weekOf(DateTime(2026, 12, 17)), 12);
    expect(cal.weekOf(DateTime(2027, 1, 7)), 13);
  });

  test('zapis tygodni z planu', () {
    final a = WeekRange.tryParse('T1 - T9')!;
    expect((a.from, a.to, a.lastPartial, a.count), (1, 9, false, null));
    final b = WeekRange.tryParse('T1 - T7.5')!;
    expect((b.from, b.to, b.lastPartial), (1, 8, true));
    final c = WeekRange.tryParse('T10 - T15 (6x)')!;
    expect((c.from, c.to, c.count), (10, 15, 6));
    final d = WeekRange.tryParse('T13')!;
    expect((d.from, d.to), (13, 13));
    expect(WeekRange.tryParse('co drugi tydzień'), isNull);
  });

  test('status zajęć w konkretnym dniu', () {
    Lesson l(String weeks, {DateTime? until}) => Lesson(
          day: 0, start: 600, end: 690, subject: 'X', type: LessonType.lecture, room: 'S101',
          weeks: WeekRange.tryParse(weeks), weeksLabel: weeks, until: until);
    // poniedziałki: 5.10 = T1, 23.11 = T8, 30.11 = T9
    expect(cal.statusOn(l('T1 - T7.5'), DateTime(2026, 11, 16)), LessonStatus.held);
    expect(cal.statusOn(l('T1 - T7.5'), DateTime(2026, 11, 23)), LessonStatus.uncertain);
    expect(cal.statusOn(l('T1 - T7.5'), DateTime(2026, 11, 30)), LessonStatus.outsideWeeks);
    expect(cal.statusOn(l('T1 - T7.5', until: DateTime(2026, 11, 23)), DateTime(2026, 11, 23)), LessonStatus.held);
    expect(cal.statusOn(l('T1 - T7.5', until: DateTime(2026, 11, 16)), DateTime(2026, 11, 23)), LessonStatus.outsideWeeks);
    expect(cal.statusOn(l('T10 - T15 (6x)'), DateTime(2026, 10, 5)), LessonStatus.outsideWeeks);
    expect(cal.statusOn(l('T1 - T9'), DateTime(2026, 10, 6)), LessonStatus.notToday);
  });
}
