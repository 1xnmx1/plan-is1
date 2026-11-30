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
        if (gap >= 5 && !compact) {
          children.add(Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text('przerwa ${durationLabel(gap)}', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: s.onSurfaceVariant)),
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
      padding: const EdgeInsets.only(bottom: 10),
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
    final skipped = !entry.status.visible;
    const mono = TextStyle(fontFamily: 'monospace', fontFamilyFallback: ['Menlo', 'Consolas', 'Courier New'], fontFeatures: tabular);

    final details = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        TypeBadge(type: l.type, short: true),
        if (live) const _Pill(text: 'TERAZ', filled: true),
        if (entry.status == LessonStatus.uncertain) const UncertainChip(),
        if (skipped) const _Pill(text: 'nie w tym tygodniu'),
        if (l.weeksLabel != null) _Pill(text: weeksText(l)),
      ]),
      SizedBox(height: compact ? 6 : 8),
      Text(l.subject, style: TextStyle(fontWeight: FontWeight.w700, height: 1.25, fontSize: compact ? 14 : 16.5)),
      if (l.room.isNotEmpty || l.teachers.isNotEmpty) ...[
        SizedBox(height: compact ? 4 : 6),
        Wrap(spacing: 12, runSpacing: 2, children: [
          if (l.room.isNotEmpty) Text(l.room, style: TextStyle(fontWeight: FontWeight.w600, fontSize: compact ? 12.5 : 13.5)),
          if (!compact)
            for (final t in l.teachers) Text(t, style: TextStyle(color: s.onSurfaceVariant, fontSize: 13.5)),
        ]),
      ],
    ]);

    final times = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(formatHm(l.start), style: mono.copyWith(fontWeight: FontWeight.w700, fontSize: compact ? 13 : 16)),
      const SizedBox(height: 2),
      Text(formatHm(l.end), style: mono.copyWith(color: s.onSurfaceVariant, fontSize: compact ? 12 : 14)),
      if (!compact) ...[
        const SizedBox(height: 6),
        Text(durationLabel(l.duration), style: TextStyle(color: s.onSurfaceVariant, fontSize: 11.5)),
      ],
    ]);

    final card = Container(
      padding: EdgeInsets.all(compact ? 10 : 14),
      decoration: BoxDecoration(
        color: s.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: live ? s.primary : s.outline, width: live ? 1.5 : 1),
      ),
      child: compact
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${formatHm(l.start)}–${formatHm(l.end)}', style: mono.copyWith(fontWeight: FontWeight.w700, fontSize: 12.5)),
              const SizedBox(height: 6),
              details,
            ])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 66, child: times),
              const SizedBox(width: 6),
              Expanded(child: details),
            ]),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: skipped ? 0.4 : (past ? 0.55 : 1),
        child: Semantics(
          button: true,
          child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => showLessonDetails(context, entry), child: card),
        ),
      ),
    );
  }
}

/// Obramowana plakietka typu zajęć, np. WYKŁAD.
class TypeBadge extends StatelessWidget {
  const TypeBadge({super.key, required this.type, this.short = false});
  final LessonType type;

  /// „LAB” zamiast „LABORATORIUM” na karcie zajęć.
  final bool short;

  @override
  Widget build(BuildContext context) {
    final c = typeColor(type);
    final text = short && type == LessonType.lab ? 'LAB' : type.label.toUpperCase();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c, width: 1.2),
      ),
      child: Text(text, style: TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.6)),
    );
  }
}

/// Stopka pod planem: legenda, objaśnienie tygodni, data aktualizacji, autorzy.
class PlanFooter extends StatelessWidget {
  const PlanFooter({super.key, required this.plan});
  final Plan plan;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final small = TextStyle(color: s.onSurfaceVariant, fontSize: 12.5, height: 1.4);
    final types = {for (final g in plan.groups) for (final l in g.lessons) l.type};
    final legend = [for (final t in LessonType.values) if (types.contains(t)) t];
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Divider(color: s.outline, height: 1),
        const SizedBox(height: 16),
        Wrap(spacing: 6, runSpacing: 6, children: [for (final t in legend) TypeBadge(type: t)]),
        const SizedBox(height: 10),
        Text('„Tyg. 1–9” oznacza, że zajęcia odbywają się tylko w tych tygodniach semestru.', style: small),
        const SizedBox(height: 8),
        Text(
          '${plan.updated == null ? '' : 'Ostatnia aktualizacja: ${dmy(plan.updated!.toLocal())}. '}Zawsze sprawdzaj zmiany w oficjalnym planie.',
          style: small,
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerRight,
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('AUTHORS:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 0.6, color: s.onSurface)),
            Text('E0sy, 1xnmx1', style: small),
          ]),
        ),
      ]),
    );
  }
}

String weeksText(Lesson l) {
  final w = l.weeks;
  if (w == null) return l.weeksLabel ?? '';
  final range = w.from == w.to ? 'Tyg. ${w.from}' : 'Tyg. ${w.from}–${w.lastPartial ? '${w.to - 1},5' : w.to}';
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
