import 'models.dart';

/// Ile zajęć grupy zmieniło się między dwiema wersjami planu.
int changedLessons(Group? before, Group? after) {
  String key(Lesson l) => [
        l.day, l.start, l.end, l.subject, l.type.name, l.room, l.teachers.join('|'),
        l.weeks?.from, l.weeks?.to, l.weeks?.lastPartial, l.until?.toIso8601String(),
      ].join('§');
  final a = {for (final l in before?.lessons ?? const <Lesson>[]) key(l)};
  final b = {for (final l in after?.lessons ?? const <Lesson>[]) key(l)};
  return a.difference(b).length + b.difference(a).length;
}
