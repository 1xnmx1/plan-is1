import 'package:material_ui/material_ui.dart';

import '../../brand/quad_theme.dart';
import '../../core/models.dart';
import '../../core/week_calendar.dart';
import '../../data/backend.dart';
import '../common/brand.dart';
import '../common/dates.dart';

/// Podgląd planu przed publikacją: ostrzeżenia, daty semestru, przerwy,
/// końce zajęć typu „T7.5”, podgląd grup.
class PlanEditor extends StatefulWidget {
  const PlanEditor({super.key, required this.program, required this.plan, required this.warnings});
  final ProgramInfo program;
  final Plan plan;
  final List<String> warnings;

  @override
  State<PlanEditor> createState() => _PlanEditorState();
}

class _PlanEditorState extends State<PlanEditor> {
  late Plan _plan = widget.plan;
  late String? _preview = widget.plan.groups.isEmpty ? null : widget.plan.groups.first.id;
  bool _busy = false;

  Semester get _sem => _plan.semester;
  void _setSem(Semester s) => setState(() => _plan = _plan.copyWith(semester: s));

  /// Zajęcia z niepełnym ostatnim tygodniem, zgrupowane po przedmiocie, typie i zapisie.
  Map<String, List<Lesson>> get _partial {
    final m = <String, List<Lesson>>{};
    for (final g in _plan.groups) {
      for (final l in g.lessons) {
        if (l.weeks?.lastPartial == true) (m['${l.subject}|${l.type.label}|${l.weeksLabel}'] ??= []).add(l);
      }
    }
    return m;
  }

  void _setUntil(String key, DateTime? until) {
    setState(() {
      _plan = _plan.copyWith(groups: [
        for (final g in _plan.groups)
          Group(id: g.id, semester: g.semester, track: g.track, lessons: [
            for (final l in g.lessons)
              '${l.subject}|${l.type.label}|${l.weeksLabel}' == key && l.weeks?.lastPartial == true
                  ? l.copyWith(until: until, clearUntil: until == null)
                  : l,
          ]),
      ]);
    });
  }

  Future<DateTime?> _pickDate(DateTime initial) =>
      showDatePicker(context: context, initialDate: initial, firstDate: DateTime(2020), lastDate: DateTime(2100));

  Future<void> _publish() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Opublikować plan?'),
        content: Text('${_plan.groups.length} grup, ${_plan.lessonCount} zajęć, start semestru ${dmy(_sem.start)}. '
            'Studenci z kodem ${widget.program.code} dostaną nową wersję i informację o zmianach w swojej grupie.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Anuluj')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Opublikuj')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final v = await Backend.instance.publish(widget.program.id, _plan.copyWith(updated: DateTime.now(), programName: widget.program.name));
      if (mounted) Navigator.pop(context, v);
    } catch (e) {
      if (mounted) showSnack(context, e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = t.colorScheme;
    Widget h(String text) => Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 8),
          child: Text(text, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
        );
    final partial = _partial;
    final group = _preview == null ? null : _plan.group(_preview!);
    final cal = WeekCalendar(_sem);

    return Scaffold(
      appBar: AppBar(title: const Text('Sprawdź i opublikuj')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _busy || _plan.groups.isEmpty ? null : _publish,
            icon: const Icon(Icons.publish_outlined),
            label: const Text('Opublikuj'),
          ),
        ),
      ),
      body: Constrained(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
          Text('${_plan.groups.length} grup · ${_plan.lessonCount} zajęć', style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
          if (_plan.sourceTitle != null) Text(_plan.sourceTitle!, style: TextStyle(color: s.onSurfaceVariant)),
          if (widget.warnings.isNotEmpty) ...[
            h('Ostrzeżenia (${widget.warnings.length})'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final w in widget.warnings.take(30))
                    Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text('• $w')),
                  if (widget.warnings.length > 30) Text('…i ${widget.warnings.length - 30} więcej'),
                ]),
              ),
            ),
          ],
          h('Semestr'),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.flag_outlined),
            title: const Text('Pierwszy dzień zajęć (T1)'),
            subtitle: Text('${dayNames[_sem.start.weekday - 1]}, ${dmy(_sem.start)}. Tydzień trwa od tego dnia tygodnia przez kolejne 7 dni.'),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () async {
              final d = await _pickDate(_sem.start);
              if (d != null) _setSem(_sem.copyWith(start: d));
            },
          ),
          for (final (i, b) in _sem.breaks.indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.beach_access_outlined),
              title: Text('Przerwa ${dmy(b.$1)} – ${dmy(b.$2)}'),
              trailing: IconButton(
                tooltip: 'Usuń',
                icon: const Icon(Icons.close),
                onPressed: () => _setSem(_sem.copyWith(breaks: [..._sem.breaks]..removeAt(i))),
              ),
            ),
          for (final (i, d) in _sem.daysOff.indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_busy_outlined),
              title: Text('Dzień wolny ${dayNames[d.weekday - 1].toLowerCase()}, ${dmy(d)}'),
              trailing: IconButton(
                tooltip: 'Usuń',
                icon: const Icon(Icons.close),
                onPressed: () => _setSem(_sem.copyWith(daysOff: [..._sem.daysOff]..removeAt(i))),
              ),
            ),
          Wrap(spacing: 8, children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Przerwa'),
              onPressed: () async {
                final r = await showDateRangePicker(context: context, firstDate: DateTime(2020), lastDate: DateTime(2100));
                if (r != null) _setSem(_sem.copyWith(breaks: [..._sem.breaks, (dateOnly(r.start), dateOnly(r.end))]));
              },
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Dzień wolny'),
              onPressed: () async {
                final d = await _pickDate(_sem.start);
                if (d != null) _setSem(_sem.copyWith(daysOff: [..._sem.daysOff, dateOnly(d)]));
              },
            ),
          ]),
          const SizedBox(height: 4),
          Text('Przerwy i dni wolne nie liczą się do tygodni T, jak w kalendarzu uczelni.', style: t.textTheme.bodySmall?.copyWith(color: s.onSurfaceVariant)),
          if (partial.isNotEmpty) ...[
            h('Zajęcia kończące się w połowie tygodnia'),
            Text('Plan nie mówi, kiedy dokładnie są ostatnie zajęcia. Bez daty studenci zobaczą w ostatnim tygodniu „może się nie odbyć”.',
                style: TextStyle(color: s.onSurfaceVariant)),
            const SizedBox(height: 8),
            for (final e in partial.entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(e.value.first.subject),
                subtitle: Text('${e.value.first.type.label} · ${e.value.first.weeksLabel} · ${e.value.length} zaj. w planach grup'
                    '${e.value.first.until == null ? '' : '\nostatnie zajęcia: ${dmy(e.value.first.until!)}'}'),
                isThreeLine: e.value.first.until != null,
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (e.value.first.until != null)
                    IconButton(tooltip: 'Usuń datę', icon: const Icon(Icons.close), onPressed: () => _setUntil(e.key, null)),
                  IconButton(
                    tooltip: 'Ustaw datę ostatnich zajęć',
                    icon: const Icon(Icons.event_outlined),
                    onPressed: () async {
                      final d = await _pickDate(e.value.first.until ?? _sem.start);
                      if (d != null) _setUntil(e.key, dateOnly(d));
                    },
                  ),
                ]),
              ),
          ],
          h('Podgląd grupy'),
          if (_plan.groups.isNotEmpty)
            DropdownButton<String>(
              value: _preview,
              items: [for (final g in _plan.groups) DropdownMenuItem(value: g.id, child: Text('${g.id}  (sem. ${g.semester}, ${g.lessons.length} zaj.)'))],
              onChanged: (v) => setState(() => _preview = v),
            ),
          if (group != null)
            for (final l in group.lessons)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(
                    width: 86,
                    child: Text('${dayShort[l.day]} ${formatHm(l.start)}', style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: tabular)),
                  ),
                  Container(width: 4, height: 34, color: typeColor(l.type)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('${l.subject}\n${[l.type.label, l.room, if (l.weeksLabel != null) l.weeksLabel!].join(' · ')}',
                        style: const TextStyle(height: 1.3)),
                  ),
                ]),
              ),
          const SizedBox(height: 16),
          Text('Dziś (${dmy(DateTime.now())}) to tydzień ${cal.weekOf(DateTime.now()) ?? '–'} tego planu.',
              style: TextStyle(color: s.onSurfaceVariant)),
        ]),
      ),
    );
  }
}
