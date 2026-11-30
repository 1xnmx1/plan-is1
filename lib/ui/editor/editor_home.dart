import 'package:material_ui/material_ui.dart';

import '../../data/backend.dart';
import '../common/brand.dart';
import 'admin_screen.dart';
import 'program_screen.dart';
import 'security_screen.dart';

class EditorHome extends StatefulWidget {
  const EditorHome({super.key});
  @override
  State<EditorHome> createState() => _EditorHomeState();
}

class _EditorHomeState extends State<EditorHome> {
  final b = Backend.instance;
  late Future<(EditorProfile?, List<ProgramInfo>, bool)> _data = _load();

  Future<(EditorProfile?, List<ProgramInfo>, bool)> _load() async {
    final p = await b.profile();
    final programs = p?.approved == true ? await b.myPrograms() : <ProgramInfo>[];
    final mfa = (await b.totpFactors()).isNotEmpty;
    return (p, programs, mfa);
  }

  void _reload() => setState(() => _data = _load());

  Future<void> _create() async {
    final r = await showDialog<ProgramInfo>(context: context, builder: (_) => const _CreateProgramDialog());
    if (r == null || !mounted) return;
    _reload();
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProgramScreen(program: r)));
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Panel opiekuna'), actions: [
        IconButton(tooltip: 'Odśwież', onPressed: _reload, icon: const Icon(Icons.refresh)),
        TextButton(onPressed: () => b.signOut(), child: const Text('Wyloguj')),
      ]),
      body: FutureBuilder(
        future: _data,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Błąd: ${snap.error}')));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final (profile, programs, mfa) = snap.data!;
          return Constrained(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
              Text(profile?.email ?? b.user?.email ?? '', style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 12),
              if (profile?.approved != true)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('Twoje konto czeka na zatwierdzenie przez administratora quad. Do tego czasu nie możesz tworzyć kierunków.',
                        style: t.textTheme.bodyLarge),
                  ),
                ),
              if (!mfa)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Card(
                    child: ListTile(
                      leading: Icon(Icons.shield_outlined, color: t.colorScheme.primary),
                      title: const Text('Włącz weryfikację dwuetapową'),
                      subtitle: Text(profile?.requireMfa == true
                          ? 'Administrator wymaga 2FA: bez niego nie opublikujesz planu.'
                          : 'Zalecane: chroni plan kierunku, nawet jeśli ktoś dostanie się do Twojej skrzynki.'),
                      onTap: () async {
                        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SecurityScreen()));
                        _reload();
                      },
                    ),
                  ),
                ),
              if (profile?.approved == true) ...[
                const SizedBox(height: 20),
                Row(children: [
                  Expanded(child: Text('Twoje kierunki', style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600))),
                  FilledButton.icon(onPressed: _create, icon: const Icon(Icons.add), label: const Text('Nowy kierunek')),
                ]),
                const SizedBox(height: 12),
                if (programs.isEmpty) Text('Nie masz jeszcze żadnego kierunku.', style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
                for (final p in programs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: ListTile(
                        title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text([p.code, if (p.faculty != null) p.faculty!].join(' · ')),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProgramScreen(program: p)));
                          _reload();
                        },
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 24),
              ListTile(
                leading: const Icon(Icons.shield_outlined),
                title: const Text('Bezpieczeństwo konta'),
                subtitle: Text(mfa ? '2FA włączone' : '2FA wyłączone'),
                onTap: () async {
                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SecurityScreen()));
                  _reload();
                },
              ),
              if (profile?.isAdmin == true)
                ListTile(
                  leading: const Icon(Icons.manage_accounts_outlined),
                  title: const Text('Administrator: opiekunowie'),
                  subtitle: const Text('zatwierdzanie kont i wymóg 2FA'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminScreen())),
                ),
            ]),
          );
        },
      ),
    );
  }
}

class _CreateProgramDialog extends StatefulWidget {
  const _CreateProgramDialog();
  @override
  State<_CreateProgramDialog> createState() => _CreateProgramDialogState();
}

class _CreateProgramDialogState extends State<_CreateProgramDialog> {
  final _name = TextEditingController();
  final _prefix = TextEditingController();
  final _faculty = TextEditingController();
  final _uni = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nowy kierunek'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'Nazwa, np. Informatyka stosowana, sem. zimowy')),
          const SizedBox(height: 12),
          TextField(
            controller: _prefix,
            textCapitalization: TextCapitalization.characters,
            maxLength: 6,
            decoration: const InputDecoration(labelText: 'Skrót do kodu, np. IS1', helperText: 'Kod będzie wyglądał tak: IS1-7KQM'),
          ),
          const SizedBox(height: 4),
          TextField(controller: _faculty, decoration: const InputDecoration(labelText: 'Wydział (opcjonalnie)')),
          const SizedBox(height: 12),
          TextField(controller: _uni, decoration: const InputDecoration(labelText: 'Uczelnia (opcjonalnie)')),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Anuluj')),
        FilledButton(
          onPressed: _busy
              ? null
              : () async {
                  if (_name.text.trim().length < 2) return setState(() => _error = 'Podaj nazwę kierunku.');
                  setState(() => _busy = true);
                  try {
                    final p = await Backend.instance.createProgram(
                      name: _name.text.trim(),
                      prefix: _prefix.text.trim(),
                      faculty: _faculty.text.trim().isEmpty ? null : _faculty.text.trim(),
                      university: _uni.text.trim().isEmpty ? null : _uni.text.trim(),
                    );
                    if (context.mounted) Navigator.pop(context, p);
                  } catch (e) {
                    setState(() {
                      _error = e.toString();
                      _busy = false;
                    });
                  }
                },
          child: const Text('Utwórz'),
        ),
      ],
    );
  }
}
