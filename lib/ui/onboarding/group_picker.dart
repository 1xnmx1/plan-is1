import 'package:material_ui/material_ui.dart';

import '../../app.dart';
import '../../core/models.dart';
import '../common/brand.dart';

/// Wybór grupy: rok → grupa (z podgrupami / specjalnościami) albo wpisanie skrótu.
class GroupPicker extends StatefulWidget {
  const GroupPicker({super.key, this.asChange = false, this.pin = false});
  final bool asChange;

  /// Tryb „przypnij inną grupę” zamiast zmiany własnej.
  final bool pin;

  @override
  State<GroupPicker> createState() => _GroupPickerState();
}

class _GroupPickerState extends State<GroupPicker> {
  int? _year;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final plan = app.plan!;
    final t = Theme.of(context);
    final years = plan.years;
    final current = app.group;
    _year ??= current?.year ?? (years.isNotEmpty ? years.first : null);

    final q = normalizeKey(_query);
    final groups = q.isEmpty
        ? plan.groups.where((g) => g.year == _year).toList()
        : plan.groups.where((g) => g.searchKey.contains(q)).toList();
    final families = <String, List<Group>>{};
    for (final g in groups) {
      (families[g.family] ??= []).add(g);
    }

    Future<void> pick(Group g) async {
      if (widget.pin) {
        if (g.id != app.groupId && !app.store.pinned.contains(g.id)) await app.togglePinned(g.id);
        if (context.mounted) Navigator.of(context).pop();
        return;
      }
      await app.chooseGroup(g.id);
      if (context.mounted && widget.asChange) Navigator.of(context).pop();
    }

    return Scaffold(
      appBar: AppBar(
        title: widget.pin
            ? const Text('Przypnij grupę')
            : widget.asChange
                ? const Text('Zmień grupę')
                : const QuadWordmark(size: 18),
        automaticallyImplyLeading: widget.asChange,
        actions: [
          if (!widget.asChange)
            TextButton(onPressed: app.logout, child: const Text('Inny kierunek')),
        ],
      ),
      body: SafeArea(
        child: Constrained(
          maxWidth: 560,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Text(plan.programName, style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(widget.pin ? 'Którą grupę przypiąć do szybkiego przełączania?' : 'Do której grupy należysz?', style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 16),
              TextField(
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Wpisz grupę, np. 131 albo IO 5-2'),
                onChanged: (v) => setState(() => _query = v),
                onSubmitted: (_) {
                  if (groups.length == 1) pick(groups.single);
                },
              ),
              const SizedBox(height: 16),
              if (q.isEmpty && years.length > 1) ...[
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: [for (final y in years) ButtonSegment(value: y, label: Text('$y. rok'))],
                  selected: {_year!},
                  onSelectionChanged: (s) => setState(() => _year = s.first),
                ),
                const SizedBox(height: 20),
              ],
              if (groups.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Nie ma takiej grupy.', textAlign: TextAlign.center, style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
                ),
              for (final e in families.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8, top: 4),
                  child: Text(_familyLabel(e.key, e.value), style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                ),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final g in e.value)
                    _GroupButton(group: g, selected: g.id == current?.id, onTap: () => pick(g)),
                ]),
                const SizedBox(height: 18),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _familyLabel(String family, List<Group> gs) {
    final g = gs.first;
    final sem = 'semestr ${g.semester}';
    if (g.track != null) return '${g.track} · $sem';
    final parts = family.split('-');
    if (gs.length > 1 && parts.length == 2) return 'Grupa ${parts[1]} · $sem';
    return sem;
  }
}

class _GroupButton extends StatelessWidget {
  const _GroupButton({required this.group, required this.selected, required this.onTap});
  final Group group;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Material(
      color: selected ? s.primary : s.surfaceContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: selected ? s.primary : s.outline)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 96, minHeight: 52),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(group.id,
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 17, color: selected ? s.onPrimary : s.onSurface, fontFeatures: const [FontFeature.tabularFigures()])),
            ),
          ),
        ),
      ),
    );
  }
}

class PinGroupScreen extends StatelessWidget {
  const PinGroupScreen({super.key});
  @override
  Widget build(BuildContext context) => const GroupPicker(asChange: true, pin: true);
}
