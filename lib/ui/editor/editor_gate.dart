import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthState;

import '../../data/backend.dart';
import '../common/brand.dart';
import 'editor_home.dart';

/// Wejście do panelu opiekuna: logowanie kodem z e-maila, potem 2FA (jeśli włączone).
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

enum _Mode { password, signUp, code }

class _EmailLogin extends StatefulWidget {
  const _EmailLogin();
  @override
  State<_EmailLogin> createState() => _EmailLoginState();
}

class _EmailLoginState extends State<_EmailLogin> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  _Mode _mode = _Mode.password;
  bool _codeSent = false;
  bool _busy = false;
  String? _error;
  String? _info;

  Future<void> _run(Future<void> Function() f) async {
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      await f();
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() => _run(() async {
    final b = Backend.instance;
    final email = _email.text.trim();
    if (!email.contains('@')) throw BackendException('Podaj adres e-mail.');
    switch (_mode) {
      case _Mode.password:
        await b.signInWithPassword(email, _password.text);
      case _Mode.signUp:
        if (_password.text.length < 10) throw BackendException('Hasło musi mieć co najmniej 10 znaków.');
        final loggedIn = await b.signUp(email, _password.text);
        if (!loggedIn) {
          _info = 'Konto utworzone. Potwierdź adres linkiem z e-maila, a potem zaloguj się hasłem.';
          _mode = _Mode.password;
        }
      case _Mode.code:
        if (!_codeSent) {
          await b.sendLoginCode(email);
          _codeSent = true;
        } else {
          await b.verifyLoginCode(email, _code.text);
        }
    }
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final title = switch (_mode) {
      _Mode.password => 'Zaloguj się',
      _Mode.signUp => 'Załóż konto opiekuna',
      _Mode.code => _codeSent ? 'Wpisz kod z e-maila' : 'Zaloguj się kodem z e-maila',
    };
    final hint = switch (_mode) {
      _Mode.password => 'Panel do wgrywania i publikowania planu kierunku.',
      _Mode.signUp => 'Nowe konto musi zatwierdzić administrator quad. Do tego czasu nie utworzysz kierunku.',
      _Mode.code => _codeSent ? 'Wysłaliśmy 6-cyfrowy kod na ${_email.text.trim()}.' : 'Wymaga skonfigurowanej poczty (SMTP) w Supabase.',
    };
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
              Text(title, style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text(hint, style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 20),
              if (!(_mode == _Mode.code && _codeSent))
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'E-mail'),
                ),
              if (_mode != _Mode.code) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _password,
                  obscureText: true,
                  autofillHints: [_mode == _Mode.signUp ? AutofillHints.newPassword : AutofillHints.password],
                  decoration: InputDecoration(labelText: 'Hasło', helperText: _mode == _Mode.signUp ? 'co najmniej 10 znaków' : null),
                  onSubmitted: (_) => _submit(),
                ),
              ],
              if (_mode == _Mode.code && _codeSent)
                TextField(
                  controller: _code,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  style: const TextStyle(fontSize: 22, letterSpacing: 6, fontWeight: FontWeight.w600),
                  decoration: const InputDecoration(labelText: 'Kod z e-maila'),
                  onSubmitted: (_) => _submit(),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!, style: TextStyle(color: t.colorScheme.error)),
                ),
              if (_info != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_info!, style: TextStyle(color: t.colorScheme.primary)),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: Text(switch (_mode) {
                  _Mode.password => 'Zaloguj',
                  _Mode.signUp => 'Załóż konto',
                  _Mode.code => _codeSent ? 'Zaloguj' : 'Wyślij kod',
                }),
              ),
              const SizedBox(height: 8),
              if (_mode != _Mode.signUp)
                TextButton(onPressed: () => setState(() => _mode = _Mode.signUp), child: const Text('Nie masz konta? Załóż je')),
              if (_mode != _Mode.password)
                TextButton(
                  onPressed: () => setState(() {
                    _mode = _Mode.password;
                    _codeSent = false;
                  }),
                  child: const Text('Mam konto, zaloguj hasłem'),
                ),
              if (_mode != _Mode.code)
                TextButton(onPressed: () => setState(() => _mode = _Mode.code), child: const Text('Zaloguj kodem z e-maila')),
              const SizedBox(height: 8),
              Text(
                'Nie pamiętasz hasła? Poproś administratora quad o reset.',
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
