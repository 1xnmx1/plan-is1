import 'package:material_ui/material_ui.dart';

import '../../brand/quad_theme.dart';
import '../../core/models.dart';
import '../../core/schedule.dart';
import '../../core/week_calendar.dart';
import '../common/dates.dart';

/// Zajęcia jednego dnia: nagłówek, karty, przerwy i linia „teraz”.
class DayColumn extends StatelessWidget {
  const DayColumn({
    super.key,
    required this.schedule,
    required this.date,
    required this.now,
    this.showHeading = false,
    this.compact = false,
    this.showSkipped = false,
  });

  final Schedule schedule;
  final DateTime date;
  final DateTime now;
  final bool showHeading;
  final bool compact;
  final bool showSkipped;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final all = schedule.day(date);
    final held = all.where((e) => e.status.visible).toList();
    final shown = showSkipped ? all.where((e) => e.status != LessonStatus.off).toList() : held;
    final isToday = dateOnly(now) == date;
    final off = schedule.calendar.isOff(date) && all.isNotEmpty;
    final week = schedule.calendar.weekOf(date);

    final children = <Widget>[];
    if (showHeading) {
      final span = held.isEmpty ? 'wolne' : '${formatHm(held.first.lesson.start)}–${formatHm(held.last.lesson.end)}';
      children.add(Padding(
        padding: EdgeInsets.only(top: compact ? 0 : 12, bottom: 10),
        child: compact
            ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(dayNames[date.weekday - 1], style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: isToday ? s.primary : s.onSurface)),
                Text('${dm(date)}${week == null ? '' : ' · T$week'} · ${held.length} zaj.', style: TextStyle(fontSize: 12, color: s.onSurfaceVariant)),
              ])
            : Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Text(dayNames[date.weekday - 1], style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18, color: isToday ? s.primary : s.onSurface)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('${dm(date)}${week == null ? '' : ' · T$week'} · ${held.length} zaj. · $span',
                      style: TextStyle(fontSize: 12.5, color: s.onSurfaceVariant)),
                ),
              ]),
      ));
    }

    if (shown.isEmpty) {
      children.add(Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: s.outline),
        ),
        child: Text(
          off ? 'Dzień wolny od zajęć.' : (all.isEmpty ? 'Brak zajęć tego dnia.' : 'W tym tygodniu nie ma tu zajęć.'),
          textAlign: TextAlign.center,
          style: TextStyle(color: s.onSurfaceVariant),
        ),
      ));
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
    }

    final nowMin = now.hour * 60 + now.minute;
    var nowLineDone = !isToday;
    DayEntry? prev;
    for (final e in shown) {
      final l = e.lesson;
      if (!nowLineDone && nowMin < l.start) {
        children.add(NowLine(time: formatHm(nowMin), compact: compact));
        nowLineDone = true;
      }
      if (prev != null && e.status.visible && prev.status.visible) {
        final gap = l.start - prev.lesson.end;
        if (gap >= 30 && !compact) {
          children.add(Padding(
            padding: const EdgeInsets.only(left: 62, bottom: 8),
            child: Text('przerwa ${durationLabel(gap)}', style: TextStyle(fontSize: 12, color: s.onSurfaceVariant)),
          ));
        }
      }
      final live = isToday && nowMin >= l.start && nowMin < l.end && e.status.visible;
      final past = isToday && nowMin >= l.end;
      if (live) nowLineDone = true;
      children.add(LessonCard(entry: e, live: live, past: past, compact: compact));
      if (e.status.visible) prev = e;
    }
    if (!nowLineDone && isToday) children.add(NowLine(time: formatHm(nowMin), compact: compact));

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }
}

class NowLine extends StatelessWidget {
  const NowLine({super.key, required this.time, this.compact = false});
  final String time;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final o = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: EdgeInsets.only(left: compact ? 0 : 62, bottom: 10),
      child: Row(children: [
        Text(time, style: TextStyle(color: o, fontSize: 12, fontWeight: FontWeight.w600, fontFeatures: tabular)),
        const SizedBox(width: 8),
        Expanded(child: Container(height: 2, decoration: BoxDecoration(color: o, borderRadius: BorderRadius.circular(2)))),
      ]),
    );
  }
}

class LessonCard extends StatelessWidget {
  const LessonCard({super.key, required this.entry, this.live = false, this.past = false, this.compact = false});
  final DayEntry entry;
  final bool live;
  final bool past;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final l = entry.lesson;
    final c = typeColor(l.type);
    final skipped = !entry.status.visible;
    final card = Container(
      decoration: BoxDecoration(
        color: QuadColors.cardTint(c, s.surface),
        borderRadius: BorderRadius.circular(12),
        border: live ? Border.all(color: s.primary, width: 1.5) : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(width: 4, color: c),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (compact)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text('${formatHm(l.start)}–${formatHm(l.end)}',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, fontFeatures: tabular)),
                    ),
                  Text(l.subject, style: TextStyle(fontWeight: FontWeight.w600, height: 1.3, fontSize: compact ? 14 : 15.5)),
                  const SizedBox(height: 2),
                  Text([l.type.label, if (l.room.isNotEmpty) l.room].join(' · '),
                      style: TextStyle(color: s.onSurfaceVariant, fontSize: 13)),
                  if (!compact && l.teachers.isNotEmpty)
                    Text(l.teachers.join(', '), style: TextStyle(color: s.onSurfaceVariant, fontSize: 12.5)),
                  if (live || entry.status == LessonStatus.uncertain || skipped || l.weeksLabel != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(spacing: 6, runSpacing: 4, children: [
                        if (live) const _Pill(text: 'Teraz', filled: true),
                        if (entry.status == LessonStatus.uncertain) const UncertainChip(),
                        if (skipped) const _Pill(text: 'nie w tym tygodniu'),
                        if (l.weeksLabel != null) _Pill(text: weeksText(l)),
                      ]),
                    ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );

    final body = compact
        ? card
        : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 52,
              child: Padding(
                padding: const EdgeInsets.only(top: 9),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(formatHm(l.start), style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: tabular)),
                  Text(formatHm(l.end), style: TextStyle(fontSize: 12, color: s.onSurfaceVariant, fontFeatures: tabular)),
                ]),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: card),
          ]);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: skipped ? 0.4 : (past ? 0.55 : 1),
        child: Semantics(
          button: true,
          child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => showLessonDetails(context, entry), child: body),
        ),
      ),
    );
  }
}

String weeksText(Lesson l) {
  final w = l.weeks;
  if (w == null) return l.weeksLabel ?? '';
  final range = w.from == w.to ? 'tyg. ${w.from}' : 'tyg. ${w.from}–${w.lastPartial ? '${w.to - 1},5' : w.to}';
  return w.count == null ? range : '$range · ${w.count} spotkań';
}

class UncertainChip extends StatelessWidget {
  const UncertainChip({super.key});
  @override
  Widget build(BuildContext context) => const _Pill(text: 'może się nie odbyć', accent: true);
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, this.filled = false, this.accent = false});
  final String text;
  final bool filled;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: filled ? s.primary : (accent ? null : s.surface.withValues(alpha: 0.7)),
        borderRadius: BorderRadius.circular(999),
        border: accent ? Border.all(color: s.primary) : null,
      ),
      child: Text(text,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: filled ? s.onPrimary : (accent ? s.primary : s.onSurfaceVariant),
          )),
    );
  }
}

Future<void> showLessonDetails(BuildContext context, DayEntry e) {
  final l = e.lesson;
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) {
      final s = Theme.of(ctx).colorScheme;
      Widget row(IconData i, String label, String value) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(i, size: 20, color: s.onSurfaceVariant),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: TextStyle(fontSize: 12, color: s.onSurfaceVariant)),
                  Text(value, style: const TextStyle(fontSize: 15)),
                ]),
              ),
            ]),
          );
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: typeColor(l.type), borderRadius: BorderRadius.circular(3))),
              const SizedBox(width: 8),
              Text(l.type.label, style: TextStyle(color: s.onSurfaceVariant, fontWeight: FontWeight.w500)),
            ]),
            const SizedBox(height: 6),
            Text(l.subject, style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            row(Icons.schedule, 'Kiedy',
                '${dayNames[l.day]}, ${formatHm(l.start)}–${formatHm(l.end)} (${durationLabel(l.duration)})'),
            if (l.room.isNotEmpty) row(Icons.place_outlined, 'Sala', l.room),
            if (l.teachers.isNotEmpty) row(Icons.person_outline, l.teachers.length > 1 ? 'Prowadzący' : 'Prowadzący', l.teachers.join('\n')),
            row(Icons.date_range_outlined, 'Tygodnie', l.weeks == null ? 'co tydzień' : '${weeksText(l)}  (w planie: ${l.weeksLabel})'),
            if (l.until != null) row(Icons.event_busy_outlined, 'Ostatnie zajęcia', dmy(l.until!)),
            if (e.status == LessonStatus.uncertain)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('To ostatni, niepełny tydzień tych zajęć. Plan nie mówi dokładnie, do kiedy trwają, więc sprawdź u prowadzącego.',
                    style: TextStyle(color: s.primary)),
              ),
          ]),
        ),
      );
    },
  );
}
