import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app.dart';
import '../../core/models.dart';
import '../../data/backend.dart';
import '../common/brand.dart';
import '../common/dates.dart';
import '../editor/editor_gate.dart';

/// Pierwszy ekran: wpisanie kodu kierunku (albo otwarcie pliku planu).
class CodeScreen extends StatefulWidget {
  const CodeScreen({super.key, this.asChange = false});

  /// Otwarty z ustawień („Zmień kierunek”), a nie przy pierwszym uruchomieniu.
  final bool asChange;

  @override
  State<CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends State<CodeScreen> {
  final _ctrl = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_ctrl.text.trim().isEmpty) {
      setState(() => _error = null);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await AppScope.read(context).enterCode(_ctrl.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
    });
    if (err == null && widget.asChange) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Future<void> _openFile() async {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['xlsx']);
    if (f == null || !mounted) return;
    final bytes = await f.readAsBytes();
    if (!mounted) return;
    final setup = await showDialog<(String, DateTime)>(context: context, builder: (_) => _LocalPlanDialog(fileName: f.name));
    if (setup == null || !mounted) return;
    setState(() => _busy = true);
    final app = AppScope.read(context);
    try {
      final r = await app.parseFile(bytes, setup.$1, setup.$2);
      if (r.plan.groups.isEmpty) {
        setState(() => _error = 'W pliku nie znalazłem żadnej grupy. Czy to eksport planu z systemu uczelni?');
      } else {
        await app.useLocalPlan(r.plan);
        if (mounted && widget.asChange) Navigator.of(context).popUntil((r) => r.isFirst);
      }
    } catch (e) {
      setState(() => _error = 'Nie udało się odczytać pliku: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final app = AppScope.of(context);
    return Scaffold(
      appBar: widget.asChange ? AppBar(title: const Text('Zmień kierunek')) : null,
      body: SafeArea(
        child: Constrained(
          maxWidth: 440,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
            children: [
              if (!widget.asChange) ...[
                const Align(alignment: Alignment.centerLeft, child: QuadWordmark(size: 34)),
                const SizedBox(height: 12),
                Text('Plan zajęć Twojej grupy, zawsze pod ręką.', style: t.textTheme.bodyLarge?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 40),
              ],
              Text('Wpisz kod kierunku', style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text('Dostaniesz go od opiekuna planu albo ze strony roku, np. IS1-7KQM.',
                  style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 16),
              TextField(
                controller: _ctrl,
                autofocus: !widget.asChange,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                enableSuggestions: false,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: 2, fontFeatures: [FontFeature.tabularFigures()]),
                decoration: InputDecoration(hintText: 'XXX-XXXX', errorText: _error, errorMaxLines: 3),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: _busy ? null : _submit, child: _busy ? const _Spinner() : const Text('Dalej')),
              const SizedBox(height: 32),
              Row(children: [
                Expanded(child: Divider(color: t.colorScheme.outline)),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('albo', style: TextStyle(color: t.colorScheme.onSurfaceVariant))),
                Expanded(child: Divider(color: t.colorScheme.outline)),
              ]),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _busy ? null : _openFile,
                icon: const Icon(Icons.upload_file_outlined),
                label: const Text('Otwórz plik planu (xlsx)'),
              ),
              const SizedBox(height: 6),
              Text('Plan z pliku działa tylko na tym urządzeniu i nie aktualizuje się sam.',
                  style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
              ...[
                const SizedBox(height: 32),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EditorGate())),
                    child: const Text('Dla opiekunów planu'),
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: Text(
                    'quad ${BackendConfig.build} · serwer: ${app.backend.enabled ? 'połączony' : BackendConfig.configured ? 'błąd połączenia' : 'brak konfiguracji'}',
                    style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();
  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white));
}

/// Nazwa kierunku i data startu semestru dla planu z pliku.
class _LocalPlanDialog extends StatefulWidget {
  const _LocalPlanDialog({required this.fileName});
  final String fileName;
  @override
  State<_LocalPlanDialog> createState() => _LocalPlanDialogState();
}

class _LocalPlanDialogState extends State<_LocalPlanDialog> {
  late final _name = TextEditingController(text: 'Mój kierunek');
  late DateTime _start = defaultSemesterStart(DateTime.now());

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Plan z pliku'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.fileName, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 16),
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'Nazwa kierunku')),
        const SizedBox(height: 16),
        const Text('Pierwszy dzień zajęć (tydzień 1)'),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          icon: const Icon(Icons.event_outlined),
          label: Text('${dayNames[_start.weekday - 1]}, ${dmy(_start)}'),
          onPressed: () async {
            final d = await showDatePicker(context: context, initialDate: _start, firstDate: DateTime(2020), lastDate: DateTime(2100));
            if (d != null) setState(() => _start = d);
          },
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Anuluj')),
        FilledButton(onPressed: () => Navigator.pop(context, (_name.text.trim().isEmpty ? 'Mój kierunek' : _name.text.trim(), dateOnly(_start))), child: const Text('Wczytaj')),
      ],
    );
  }
}

/// Domyślny start semestru: 1 października (zimowy) albo ostatni poniedziałek lutego (letni).
DateTime defaultSemesterStart(DateTime now) {
  if (now.month >= 9) return DateTime(now.year, 10, 1);
  if (now.month <= 1) return DateTime(now.year - 1, 10, 1);
  return DateTime(now.year, 2, 20);
}
