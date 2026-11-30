import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Factor;

import '../../data/backend.dart';
import '../common/brand.dart';

/// Włączanie i wyłączanie 2FA (TOTP). Wyłączenie wymaga aktualnego kodu.
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});
  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  final b = Backend.instance;
  late Future<List<Factor>> _factors = b.totpFactors();

  // trwające włączanie
  String? _enrollId;
  String? _qrSvg;
  String? _secret;
  final _code = TextEditingController();
  String? _error;
  bool _busy = false;

  void _reload() => setState(() => _factors = b.totpFactors());

  Future<void> _startEnroll(int existing) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await b.enrollTotp(existing == 0 ? 'quad' : 'quad (zapasowe ${existing + 1})');
      setState(() {
        _enrollId = r.id;
        _qrSvg = r.totp?.qrCode;
        _secret = r.totp?.secret;
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _confirmEnroll() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await b.verifyTotp(_enrollId!, _code.text);
      _enrollId = null;
      _qrSvg = null;
      _secret = null;
      _code.clear();
      if (mounted) showSnack(context, 'Weryfikacja dwuetapowa jest włączona.');
      _reload();
    } catch (_) {
      setState(() => _error = 'Kod się nie zgadza. Sprawdź godzinę w telefonie i wpisz aktualny kod.');
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _cancelEnroll() async {
    if (_enrollId != null) await b.cancelEnrollment(_enrollId!);
    setState(() {
      _enrollId = null;
      _qrSvg = null;
      _code.clear();
      _error = null;
    });
  }

  Future<void> _disable(Factor f) async {
    final code = await showDialog<String>(context: context, builder: (_) => _CodeDialog(name: f.friendlyName ?? 'quad'));
    if (code == null) return;
    try {
      await b.disableTotp(f.id, code);
      if (mounted) showSnack(context, 'Usunięto urządzenie 2FA.');
    } catch (_) {
      if (mounted) showSnack(context, 'Kod się nie zgadza. 2FA zostaje włączone.');
    }
    _reload();
  }

  @override
  void dispose() {
    if (_enrollId != null) b.cancelEnrollment(_enrollId!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Bezpieczeństwo konta')),
      body: FutureBuilder(
        future: _factors,
        builder: (context, snap) {
          final factors = snap.data ?? const <Factor>[];
          return Constrained(
            maxWidth: 520,
            child: ListView(padding: const EdgeInsets.all(20), children: [
              Text('Weryfikacja dwuetapowa (2FA)', style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text(
                'Po włączeniu przy logowaniu potrzebny jest też 6-cyfrowy kod z aplikacji, np. Google Authenticator, Authy, Aegis albo 1Password. '
                'Wyłączenie 2FA wymaga podania aktualnego kodu.',
                style: TextStyle(color: t.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              if (!snap.hasData) const Center(child: CircularProgressIndicator()),
              for (final f in factors)
                Card(
                  child: ListTile(
                    leading: Icon(Icons.verified_user_outlined, color: t.colorScheme.primary),
                    title: Text(f.friendlyName ?? 'Aplikacja uwierzytelniająca'),
                    subtitle: Text('dodane ${f.createdAt.day}.${f.createdAt.month}.${f.createdAt.year}'),
                    trailing: TextButton(onPressed: () => _disable(f), child: const Text('Usuń')),
                  ),
                ),
              if (snap.hasData && _enrollId == null) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _busy ? null : () => _startEnroll(factors.length),
                  icon: const Icon(Icons.add),
                  label: Text(factors.isEmpty ? 'Włącz 2FA' : 'Dodaj zapasowe urządzenie'),
                ),
                if (factors.length == 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('Zapasowe urządzenie pozwoli się zalogować, gdy zgubisz telefon.',
                        style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                  ),
              ],
              if (_enrollId != null) ...[
                const SizedBox(height: 8),
                const Text('1. Zeskanuj kod w aplikacji uwierzytelniającej'),
                const SizedBox(height: 12),
                if (_qrSvg != null)
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      color: Colors.white,
                      child: SvgPicture.string(_qrSvg!, width: 200, height: 200),
                    ),
                  ),
                if (_secret != null) ...[
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton.icon(
                      icon: const Icon(Icons.copy_outlined, size: 18),
                      label: const Text('Nie możesz zeskanować? Skopiuj klucz'),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: _secret!));
                        showSnack(context, 'Skopiowano klucz. Wklej go w aplikacji jako „wpisz klucz ręcznie”.');
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                const Text('2. Wpisz kod, który pokazuje aplikacja'),
                const SizedBox(height: 8),
                TextField(
                  controller: _code,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(fontSize: 22, letterSpacing: 6, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(labelText: 'Kod 2FA', errorText: _error),
                  onSubmitted: (_) => _confirmEnroll(),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  TextButton(onPressed: _busy ? null : _cancelEnroll, child: const Text('Anuluj')),
                  const Spacer(),
                  FilledButton(onPressed: _busy ? null : _confirmEnroll, child: const Text('Potwierdź i włącz')),
                ]),
              ],
              if (_error != null && _enrollId == null)
                Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: t.colorScheme.error))),
            ]),
          );
        },
      ),
    );
  }
}

class _CodeDialog extends StatefulWidget {
  const _CodeDialog({required this.name});
  final String name;
  @override
  State<_CodeDialog> createState() => _CodeDialogState();
}

class _CodeDialogState extends State<_CodeDialog> {
  final _c = TextEditingController();
  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Usunąć urządzenie 2FA?'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Żeby usunąć „${widget.name}”, wpisz aktualny kod z tej aplikacji.'),
          const SizedBox(height: 12),
          TextField(
            controller: _c,
            autofocus: true,
            keyboardType: TextInputType.number,
            style: const TextStyle(fontSize: 20, letterSpacing: 5, fontWeight: FontWeight.w600),
            decoration: const InputDecoration(labelText: 'Kod 2FA'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Anuluj')),
          FilledButton(onPressed: () => Navigator.pop(context, _c.text), child: const Text('Usuń')),
        ],
      );
}
