import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/models.dart';
import '../../core/xlsx_parser.dart';
import '../../data/backend.dart';
import '../common/brand.dart';
import '../common/dates.dart';
import '../onboarding/code_screen.dart' show defaultSemesterStart;
import '../settings/settings_screen.dart' show shareLink;
import 'plan_editor.dart';

/// Kierunek w panelu opiekuna: kod, publikacja planu, współopiekunowie.
class ProgramScreen extends StatefulWidget {
  const ProgramScreen({super.key, required this.program});
  final ProgramInfo program;
  @override
  State<ProgramScreen> createState() => _ProgramScreenState();
}

class _ProgramScreenState extends State<ProgramScreen> {
  final b = Backend.instance;
  late String _code = widget.program.code;
  late Future<Plan?> _published = b.latestPublished(widget.program.id);
  late Future<List<({String userId, String email, String role})>> _editors = b.programEditors(widget.program.id);
  bool _busy = false;

  Future<void> _rotate() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Wygenerować nowy kod?'),
        content: const Text('Stary kod przestanie działać. Studenci, którzy go używają, dalej zobaczą ostatni zapisany plan, '
            'ale aplikacja poprosi ich o nowy kod. Zrób to np. gdy kod trafił w niepowołane ręce.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Anuluj')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Nowy kod')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final c = await b.rotateCode(widget.program.id);
      setState(() => _code = c);
    } catch (e) {
      if (mounted) showSnack(context, e.toString());
    }
  }

  Future<void> _upload() async {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['xlsx']);
    if (f == null || !mounted) return;
    final bytes = await f.readAsBytes();
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      final prev = await _published;
      final start = prev?.semester.start ?? defaultSemesterStart(DateTime.now());
      final r = await compute(_parse, (bytes, widget.program.name, start));
      if (!mounted) return;
      var plan = r.plan;
      if (prev != null) plan = plan.copyWith(semester: prev.semester); // zachowaj przerwy i daty
      await _openEditor(plan, r.warnings);
    } catch (e) {
      if (mounted) showSnack(context, 'Nie udało się odczytać pliku: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static ParseResult _parse((Uint8List, String, DateTime) a) =>
      XlsxPlanParser.parse(a.$1, programName: a.$2, semesterStart: a.$3);

  Future<void> _openEditor(Plan plan, List<String> warnings) async {
    final published = await Navigator.of(context).push<int>(MaterialPageRoute(
      builder: (_) => PlanEditor(program: widget.program, plan: plan, warnings: warnings),
    ));
    if (published != null && mounted) {
      showSnack(context, 'Opublikowano wersję $published. Aplikacje studentów pobiorą ją przy najbliższym sprawdzeniu.');
      setState(() => _published = b.latestPublished(widget.program.id));
    }
  }

  Future<void> _addEditor() async {
    final c = TextEditingController();
    final email = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Dodaj opiekuna'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Ta osoba musi najpierw raz zalogować się do panelu i zostać zatwierdzona.'),
          const SizedBox(height: 12),
          TextField(controller: c, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'E-mail')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Anuluj')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Dodaj')),
        ],
      ),
    );
    if (email == null || email.trim().isEmpty) return;
    try {
      await b.addEditor(widget.program.id, email);
    } catch (e) {
      if (mounted) showSnack(context, e.toString());
    }
    setState(() => _editors = b.programEditors(widget.program.id));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final link = shareLink(_code, null).toString();
    return Scaffold(
      appBar: AppBar(title: Text(widget.program.name)),
      body: Constrained(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Kod kierunku', style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
                    const SizedBox(height: 4),
                    SelectableText(_code, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w600, letterSpacing: 1.5)),
                    const SizedBox(height: 8),
                    Text('Studenci wpisują go raz w aplikacji. Możesz też wysłać link albo pokazać kod QR.',
                        style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.copy_outlined, size: 18),
                        label: const Text('Kopiuj kod'),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: _code));
                          showSnack(context, 'Skopiowano kod');
                        },
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.link, size: 18),
                        label: const Text('Kopiuj link'),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: link));
                          showSnack(context, 'Skopiowano link');
                        },
                      ),
                      TextButton(onPressed: _rotate, child: const Text('Nowy kod')),
                    ]),
                  ]),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                  child: QrImageView(data: link, size: 120, backgroundColor: Colors.white),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 24),
          Text('Plan', style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          FutureBuilder(
            future: _published,
            builder: (context, snap) {
              final p = snap.data;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      snap.connectionState != ConnectionState.done
                          ? 'Sprawdzam…'
                          : p == null
                              ? 'Plan nie jest jeszcze opublikowany.'
                              : 'Opublikowana wersja ${p.version}: ${p.groups.length} grup, ${p.lessonCount} zajęć, start ${dmy(p.semester.start)}.',
                    ),
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      FilledButton.icon(
                        onPressed: _busy ? null : _upload,
                        icon: _busy
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.upload_file_outlined),
                        label: const Text('Wgraj plan (xlsx)'),
                      ),
                      if (p != null)
                        OutlinedButton.icon(
                          onPressed: () => _openEditor(p, const []),
                          icon: const Icon(Icons.edit_calendar_outlined),
                          label: const Text('Popraw daty i przerwy'),
                        ),
                    ]),
                  ]),
                ),
              );
            },
          ),
          const SizedBox(height: 24),
          Row(children: [
            Expanded(child: Text('Opiekunowie kierunku', style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600))),
            TextButton.icon(onPressed: _addEditor, icon: const Icon(Icons.person_add_alt), label: const Text('Dodaj')),
          ]),
          FutureBuilder(
            future: _editors,
            builder: (context, snap) => Column(children: [
              for (final e in snap.data ?? const <({String userId, String email, String role})>[])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(e.role == 'owner' ? Icons.star_outline : Icons.person_outline),
                  title: Text(e.email),
                  subtitle: Text(e.role == 'owner' ? 'właściciel' : 'opiekun'),
                  trailing: e.role == 'owner'
                      ? null
                      : IconButton(
                          tooltip: 'Usuń',
                          icon: const Icon(Icons.close),
                          onPressed: () async {
                            try {
                              await b.removeEditor(widget.program.id, e.userId);
                            } catch (err) {
                              if (context.mounted) showSnack(context, err.toString());
                            }
                            setState(() => _editors = b.programEditors(widget.program.id));
                          },
                        ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
