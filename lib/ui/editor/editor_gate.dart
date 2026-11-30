import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthState;

import '../../data/backend.dart';
import '../common/brand.dart';
import 'editor_home.dart';

/// Wejście do panelu opiekuna: logowanie e-mailem i hasłem, potem 2FA (jeśli włączone).
class EditorGate extends StatefulWidget {
  const EditorGate({super.key});

  @override
  State<EditorGate> createState() => _EditorGateState();
}

class _EditorGateState extends State<EditorGate> {
  final b = Backend.instance;
  StreamSubscription<AuthState>? _sub;

  @override
  void initState() {
    super.initState();
    if (b.enabled) _sub = b.client.auth.onAuthStateChange.listen((_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!b.enabled) {
      return Scaffold(
        appBar: AppBar(title: const Text('Panel opiekuna')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              BackendConfig.configured
                  ? 'Nie udało się połączyć z serwerem quad (${BackendConfig.url}).\n${b.initError ?? ''}'
                  : 'Ta wersja aplikacji nie ma połączenia z serwerem.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    if (b.user == null) return const _EmailLogin();
    if (b.needsMfa) return _MfaChallenge(onDone: () => setState(() {}));
    return const EditorHome();
  }
}

class _EmailLogin extends StatefulWidget {
  const _EmailLogin();
  @override
  State<_EmailLogin> createState() => _EmailLoginState();
}

class _EmailLoginState extends State<_EmailLogin> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    final email = _email.text.trim();
    if (!email.contains('@') || _password.text.isEmpty) {
      setState(() => _error = 'Wpisz e-mail i hasło.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Backend.instance.signInWithPassword(email, _password.text);
    } catch (_) {
      _error = 'Nieprawidłowy e-mail lub hasło.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Panel opiekuna')),
      body: Constrained(
        maxWidth: 440,
        child: AutofillGroup(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const QuadWordmark(size: 26),
              const SizedBox(height: 24),
              Text('Zaloguj się', style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text('Panel do wgrywania i publikowania planu kierunku.', style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 20),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: 'E-mail'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                decoration: InputDecoration(labelText: 'Hasło', errorText: _error),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: _busy ? null : _submit, child: const Text('Zaloguj')),
              const SizedBox(height: 16),
              Text(
                'Konta opiekunów zakłada administrator quad. Nie pamiętasz hasła? Poproś go o reset.',
                style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MfaChallenge extends StatefulWidget {
  const _MfaChallenge({required this.onDone});
  final VoidCallback onDone;
  @override
  State<_MfaChallenge> createState() => _MfaChallengeState();
}

class _MfaChallengeState extends State<_MfaChallenge> {
  final _code = TextEditingController();
  String? _error;
  bool _busy = false;

  Future<void> _verify() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final b = Backend.instance;
      final factors = await b.totpFactors();
      if (factors.isEmpty) throw BackendException('Brak skonfigurowanego 2FA.');
      Object? last;
      for (final f in factors) {
        try {
          await b.verifyTotp(f.id, _code.text);
          widget.onDone();
          return;
        } catch (e) {
          last = e;
        }
      }
      throw last!;
    } catch (_) {
      setState(() => _error = 'Kod się nie zgadza albo wygasł. Wpisz aktualny kod z aplikacji.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Weryfikacja dwuetapowa'),
        actions: [TextButton(onPressed: () => Backend.instance.signOut(), child: const Text('Wyloguj'))],
      ),
      body: Constrained(
        maxWidth: 440,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Icon(Icons.shield_outlined, size: 40, color: t.colorScheme.primary),
            const SizedBox(height: 16),
            Text('Wpisz kod z aplikacji uwierzytelniającej', style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(
              'Twoje konto ma włączone 2FA. Bez kodu panel nie pozwoli niczego zmienić.',
              style: TextStyle(color: t.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _code,
              autofocus: true,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              style: const TextStyle(fontSize: 22, letterSpacing: 6, fontWeight: FontWeight.w600),
              decoration: InputDecoration(labelText: 'Kod 2FA', errorText: _error),
              onSubmitted: (_) => _verify(),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _busy ? null : _verify, child: const Text('Potwierdź')),
            const SizedBox(height: 12),
            Text(
              'Zgubiony telefon? Napisz do administratora quad, który po sprawdzeniu tożsamości zresetuje 2FA.',
              style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
