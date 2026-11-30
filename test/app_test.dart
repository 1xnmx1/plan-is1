import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quad/app.dart';
import 'package:quad/core/models.dart';
import 'package:quad/core/plan_diff.dart';
import 'package:quad/core/schedule.dart';
import 'package:quad/data/app_state.dart';
import 'package:quad/data/local_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Plan samplePlan({String room = 'S101'}) => Plan(
      programName: 'Informatyka stosowana',
      semester: Semester(start: DateTime(2026, 10, 1)),
      groups: [
        Group(id: '1-3-1', semester: 1, lessons: [
          Lesson(day: 0, start: 480, end: 605, subject: 'Algorytmika', type: LessonType.lecture, room: room,
              weeks: WeekRange.tryParse('T1 - T9'), weeksLabel: 'T1 - T9'),
          const Lesson(day: 3, start: 600, end: 690, subject: 'Algebra', type: LessonType.exercises, room: 'S104'),
        ]),
        const Group(id: '1-3-2', semester: 1, lessons: []),
        const Group(id: 'IO 5-2', semester: 5, track: 'IO', lessons: []),
      ],
    );

Future<AppState> boot(Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues(prefs);
  final s = AppState(await LocalStore.open());
  await s.init();
  addTearDown(s.dispose);
  return s;
}

void main() {
  testWidgets('bez kodu: ekran wpisywania kodu', (t) async {
    final s = await boot({});
    expect(s.stage, AppStage.needsProgram);
    await t.pumpWidget(QuadApp(state: s));
    await t.pumpAndSettle();
    expect(find.text('Wpisz kod kierunku'), findsOneWidget);
    expect(find.text('Otwórz plik planu (xlsx)'), findsOneWidget);
  });

  testWidgets('zapamiętany plan i grupa: od razu plan; wylogowanie czyści wszystko', (t) async {
    final s = await boot({
      'quad.plan': jsonEncode(samplePlan().toJson()),
      'quad.source': 'code',
      'quad.code': 'IS1-7KQM',
      'quad.group': '1-3-1',
    });
    expect(s.stage, AppStage.ready);
    await t.pumpWidget(QuadApp(state: s));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('1-3-1'), findsOneWidget);
    await s.logout();
    expect(s.stage, AppStage.needsProgram);
    expect(s.store.code, isNull);
    expect(s.store.group, isNull);
    expect(s.store.plan, isNull);
  });

  testWidgets('wybór grupy: skrót „131” znajduje 1-3-1', (t) async {
    final s = await boot({'quad.plan': jsonEncode(samplePlan().toJson()), 'quad.source': 'file'});
    expect(s.stage, AppStage.needsGroup);
    await t.pumpWidget(QuadApp(state: s));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '131');
    await t.pumpAndSettle();
    expect(find.text('1-3-1'), findsOneWidget);
    expect(find.text('1-3-2'), findsNothing);
    await t.tap(find.text('1-3-1'));
    await t.pumpAndSettle();
    expect(s.groupId, '1-3-1');
    expect(s.store.group, '1-3-1');
  });

  test('teraz / następne i zmiany w grupie', () {
    final p = samplePlan();
    final sch = Schedule(p, p.group('1-3-1')!);
    // pn 30.11.2026 = T9: wykład się odbywa
    expect(sch.current(DateTime(2026, 11, 30, 9, 0))?.lesson.subject, 'Algorytmika');
    // pn 7.12.2026 = T10: wykładu już nie ma, następne są ćwiczenia w czwartek
    final n = sch.next(DateTime(2026, 12, 7, 7, 0))!;
    expect((n.lesson.subject, n.date), ('Algebra', DateTime(2026, 12, 10)));
    expect(changedLessons(p.group('1-3-1'), samplePlan(room: 'S102').group('1-3-1')), 2);
    expect(changedLessons(p.group('1-3-1'), samplePlan().group('1-3-1')), 0);
  });
}
