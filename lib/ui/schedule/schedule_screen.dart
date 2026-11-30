import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app.dart';
import '../../brand/quad_theme.dart';
import '../../core/models.dart';
import '../../core/schedule.dart';
import '../../core/week_calendar.dart';
import '../../data/app_state.dart';
import '../common/brand.dart';
import '../common/dates.dart';
import '../onboarding/code_screen.dart';
import '../onboarding/group_picker.dart';
import '../settings/settings_screen.dart';
import 'lesson_card.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  late DateTime _now = DateTime.now();
  late DateTime _week = _defaultWeek(_now);

  /// Indeks dnia (0 = pn) albo -1 dla widoku całego tygodnia.
  late int _day = _defaultDay(_now);
  Timer? _tick;

  static DateTime _defaultWeek(DateTime now) =>
      now.weekday >= 6 ? addDays(mondayOf(now), 7) : mondayOf(now);
  static int _defaultDay(DateTime now) => now.weekday >= 6 ? 0 : now.weekday - 1;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => setState(() => _now = DateTime.now()));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _goToday() => setState(() {
        _now = DateTime.now();
        _week = _defaultWeek(_now);
        _day = _defaultDay(_now);
      });

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final plan = app.plan!;
    final group = app.group!;
    final schedule = Schedule(plan, group);
    final t = Theme.of(context);
    final days = schedule.hasWeekend() ? 7 : 5;
    final wide = MediaQuery.sizeOf(context).width >= 960;

    if (app.notice != null) {
      final text = app.notice!;
      app.clearNotice();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showSnack(context, text);
      });
    }

    final isCurrentWeek = _week == _defaultWeek(_now);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          _Header(app: app),
          if (app.codeExpired) _ExpiredBanner(),
          _WeekBar(
            week: _week,
            isCurrent: isCurrentWeek,
            onPrev: () => setState(() => _week = addDays(_week, -7)),
            onNext: () => setState(() => _week = addDays(_week, 7)),
            onToday: _goToday,
          ),
          if (!wide)
            _DayTabs(
              week: _week,
              days: days,
              selected: _day,
              today: dateOnly(_now),
              calendar: schedule.calendar,
              onSelect: (i) => setState(() => _day = i),
            ),
          Divider(height: 1, color: t.colorScheme.outline),
          Expanded(
            child: RefreshIndicator(
              color: t.colorScheme.primary,
              onRefresh: () => app.refresh(manual: true),
              child: wide
                  ? _WeekGrid(schedule: schedule, week: _week, days: days, now: _now, showSkipped: app.store.showSkipped)
                  : _DayList(
                      schedule: schedule,
                      dates: _day < 0 ? [for (var i = 0; i < days; i++) addDays(_week, i)] : [addDays(_week, _day)],
                      now: _now,
                      showNowNext: isCurrentWeek,
                      showSkipped: app.store.showSkipped,
                    ),
            ),
          ),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ nagłówek

class _Header extends StatelessWidget {
  const _Header({required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 8),
      child: Row(children: [
        const QuadWordmark(size: 20),
        const Spacer(),
        Material(
          color: Colors.transparent,
          shape: StadiumBorder(side: BorderSide(color: s.outline)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => _groupSheet(context, app),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(app.groupId!, style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: tabular)),
                const SizedBox(width: 4),
                Icon(Icons.expand_more, size: 18, color: s.onSurfaceVariant),
              ]),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Ustawienia',
          icon: const Icon(Icons.settings_outlined),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
        ),
      ]),
    );
  }
}

Future<void> _groupSheet(BuildContext context, AppState app) => showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final pinned = app.store.pinned.where((id) => app.plan?.group(id) != null).toList();
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(app.plan!.programName, style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            ),
            ListTile(leading: const Icon(Icons.check), title: Text('Grupa ${app.groupId}'), subtitle: const Text('wybrana')),
            for (final id in pinned)
              ListTile(
                leading: const Icon(Icons.push_pin_outlined),
                title: Text('Grupa $id'),
                subtitle: const Text('przypięta, stuknij, by przełączyć'),
                onTap: () {
                  Navigator.pop(ctx);
                  app.switchTo(id);
                },
                trailing: IconButton(tooltip: 'Odepnij', icon: const Icon(Icons.close), onPressed: () {
                  Navigator.pop(ctx);
                  app.togglePinned(id);
                }),
              ),
            ListTile(
              leading: const Icon(Icons.swap_horiz),
              title: const Text('Zmień grupę'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GroupPicker(asChange: true)));
              },
            ),
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Przypnij inną grupę'),
              subtitle: const Text('np. znajomego albo drugą grupę laboratoryjną'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PinGroupScreen()));
              },
            ),
            const SizedBox(height: 8),
          ]),
        );
      },
    );

class _ExpiredBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(color: s.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        const Expanded(child: Text('Kod kierunku jest nieaktualny. Pokazuję ostatni zapisany plan.')),
        TextButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CodeScreen(asChange: true))),
          child: const Text('Wpisz nowy'),
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ tydzień i dni

class _WeekBar extends StatelessWidget {
  const _WeekBar({required this.week, required this.isCurrent, required this.onPrev, required this.onNext, required this.onToday});
  final DateTime week;
  final bool isCurrent;
  final VoidCallback onPrev, onNext, onToday;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final end = addDays(week, 4);
    final range = week.month == end.month ? '${week.day}–${longDate(end)}' : '${longDate(week)} – ${longDate(end)}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(children: [
        IconButton(tooltip: 'Poprzedni tydzień', onPressed: onPrev, icon: const Icon(Icons.chevron_left)),
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: isCurrent ? null : onToday,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                Text(range, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(isCurrent ? 'ten tydzień' : 'wróć do bieżącego tygodnia',
                    style: TextStyle(fontSize: 12, color: isCurrent ? s.onSurfaceVariant : s.primary, fontWeight: isCurrent ? FontWeight.w400 : FontWeight.w600)),
              ]),
            ),
          ),
        ),
        IconButton(tooltip: 'Następny tydzień', onPressed: onNext, icon: const Icon(Icons.chevron_right)),
      ]),
    );
  }
}

class _DayTabs extends StatelessWidget {
  const _DayTabs({required this.week, required this.days, required this.selected, required this.today, required this.calendar, required this.onSelect});
  final DateTime week;
  final int days;
  final int selected;
  final DateTime today;
  final WeekCalendar calendar;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    Widget tab(int i, String label, String sub, {bool isToday = false}) {
      final on = i == selected;
      return Expanded(
        child: InkWell(
          onTap: () => onSelect(i),
          child: Container(
            padding: const EdgeInsets.only(top: 6, bottom: 8),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: on ? s.primary : Colors.transparent, width: 2))),
            child: Column(children: [
              Text(label, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: on ? s.onSurface : s.onSurfaceVariant)),
              const SizedBox(height: 2),
              Text(sub,
                  style: TextStyle(
                      fontSize: 11,
                      fontFeatures: tabular,
                      fontWeight: isToday ? FontWeight.w600 : FontWeight.w400,
                      color: isToday ? s.primary : s.onSurfaceVariant)),
            ]),
          ),
        ),
      );
    }

    return Row(children: [
      for (var i = 0; i < days; i++)
        () {
          final d = addDays(week, i);
          final w = calendar.weekOf(d);
          final isToday = d == today;
          return tab(i, dayShort[i], isToday ? 'dziś' : (w == null ? dm(d) : '${dm(d)} · T$w'), isToday: isToday);
        }(),
      tab(-1, 'Tydz.', 'wszystko'),
    ]);
  }
}

// ------------------------------------------------------------------ lista dnia

class _DayList extends StatelessWidget {
  const _DayList({required this.schedule, required this.dates, required this.now, required this.showNowNext, required this.showSkipped});
  final Schedule schedule;
  final List<DateTime> dates;
  final DateTime now;
  final bool showNowNext;
  final bool showSkipped;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    if (showNowNext && dates.length == 1 && dates.first == dateOnly(now)) {
      final card = NowNextCard(schedule: schedule, now: now);
      children.add(card);
    }
    for (final d in dates) {
      children.add(DayColumn(schedule: schedule, date: d, now: now, showHeading: dates.length > 1, showSkipped: showSkipped));
    }
    children.add(PlanFooter(plan: schedule.plan));
    return Constrained(
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: children,
      ),
    );
  }
}

class _WeekGrid extends StatelessWidget {
  const _WeekGrid({required this.schedule, required this.week, required this.days, required this.now, required this.showSkipped});
  final Schedule schedule;
  final DateTime week;
  final int days;
  final DateTime now;
  final bool showSkipped;

  @override
  Widget build(BuildContext context) {
    final isCurrent = mondayOf(now) == week || (now.weekday >= 6 && addDays(mondayOf(now), 7) == week);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
      children: [
        if (isCurrent) Constrained(maxWidth: 560, child: NowNextCard(schedule: schedule, now: now)),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < days; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: DayColumn(schedule: schedule, date: addDays(week, i), now: now, showHeading: true, compact: true, showSkipped: showSkipped),
              ),
            ),
        ]),
        PlanFooter(plan: schedule.plan),
      ],
    );
  }
}

/// Karta na górze: trwające albo najbliższe zajęcia.
class NowNextCard extends StatelessWidget {
  const NowNextCard({super.key, required this.schedule, required this.now});
  final Schedule schedule;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final cur = schedule.current(now);
    final next = schedule.next(now);
    final e = cur ?? next;
    if (e == null) return const SizedBox.shrink();
    final l = e.lesson;
    final color = typeColor(l.type);
    final String head;
    if (cur != null) {
      head = 'Teraz · do ${formatHm(l.end)}';
    } else {
      final sameDay = dateOnly(e.date) == dateOnly(now);
      head = 'Następne · ${sameDay ? inLabel(e.startsAt.difference(now)) : '${dayNames[e.date.weekday - 1].toLowerCase()}, ${formatHm(l.start)}'}';
    }
    final progress = cur == null ? null : (now.difference(e.startsAt).inSeconds / (l.duration * 60)).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: s.surfaceContainer,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cur != null ? s.primary : s.outline, width: cur != null ? 1.5 : 1),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(head, style: TextStyle(color: s.primary, fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 6),
          Text(l.subject, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 18, height: 1.25)),
          const SizedBox(height: 4),
          Row(children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                [l.type.label, if (l.room.isNotEmpty) l.room, if (cur == null) '${formatHm(l.start)}–${formatHm(l.end)}'].join(' · '),
                style: TextStyle(color: s.onSurfaceVariant),
              ),
            ),
          ]),
          if (e.status == LessonStatus.uncertain) ...[
            const SizedBox(height: 6),
            const UncertainChip(),
          ],
          if (progress != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: progress, minHeight: 4, color: s.primary, backgroundColor: s.outline),
            ),
          ],
        ]),
      ),
    );
  }
}
