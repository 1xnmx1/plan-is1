import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/models.dart';

/// Adres i klucz publiczny projektu Supabase podaje się przy budowaniu:
/// flutter run --dart-define=SUPABASE_URL=https://xxx.supabase.co --dart-define=SUPABASE_ANON_KEY=...
/// Klucz „anon” jest publiczny z założenia; dostęp pilnują reguły w bazie.
class BackendConfig {
  static const _rawUrl = String.fromEnvironment('SUPABASE_URL');
  static const _rawKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Adres projektu w postaci https://xxxx.supabase.co, nawet gdy w sekrecie
  /// jest spacja, brak https:// albo doklejone /rest/v1.
  static String get url => normalizeUrl(_rawUrl);
  static String get anonKey => _rawKey.trim().replaceAll('"', '').replaceAll("'", '');

  static String normalizeUrl(String raw) {
    var u = raw.trim().replaceAll('"', '').replaceAll("'", '');
    if (u.isEmpty) return u;
    if (!u.startsWith(RegExp('https?://'))) u = 'https://$u';
    u = u.replaceFirst(RegExp(r'/(rest|auth)/v1.*$'), '');
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    return u;
  }

  static const build = String.fromEnvironment('QUAD_BUILD', defaultValue: 'dev');
  static bool get configured => url.isNotEmpty && anonKey.isNotEmpty;
}

class BackendException implements Exception {
  BackendException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Opublikowany plan pobrany po kodzie.
class RemotePlan {
  RemotePlan({required this.code, required this.programName, required this.version, required this.plan});
  final String code;
  final String programName;
  final int version;
  final Plan? plan;
}

class Backend {
  Backend._();
  static final instance = Backend._();

  bool _ready = false;
  bool get enabled => _ready;

  /// Powód, dla którego połączenie z serwerem się nie udało (do pokazania opiekunowi).
  String? initError;

  Future<void> init() async {
    if (!BackendConfig.configured || _ready) return;
    try {
      await Supabase.initialize(url: BackendConfig.url, publishableKey: BackendConfig.anonKey);
      _ready = true;
      initError = null;
    } catch (e) {
      initError = '$e';
      rethrow;
    }
  }

  SupabaseClient get client {
    if (!_ready) throw BackendException('Serwer quad nie jest skonfigurowany w tej wersji aplikacji.');
    return Supabase.instance.client;
  }

  // ------------------------------------------------------------ student

  /// Pobiera plan po kodzie. Zwraca null, gdy kod nie istnieje.
  Future<RemotePlan?> fetchPlan(String code) async {
    final res = await _guard(() => client.rpc('get_plan', params: {'p_code': code}));
    if (res == null) return null;
    final m = (res as Map).cast<String, dynamic>();
    final data = m['plan'];
    return RemotePlan(
      code: m['code'] as String,
      programName: m['name'] as String,
      version: (m['version'] as num).toInt(),
      plan: data == null ? null : Plan.fromJson((data as Map).cast<String, dynamic>()),
    );
  }

  /// Numer najnowszej wersji albo null, gdy kod jest nieaktualny.
  Future<int?> planVersion(String code) async {
    final res = await _guard(() => client.rpc('plan_version', params: {'p_code': code}));
    return res == null ? null : (res as num).toInt();
  }

  Future<T> _guard<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on PostgrestException catch (e) {
      throw BackendException(e.message);
    } on AuthException catch (e) {
      throw BackendException(e.message);
    }
  }

  // ------------------------------------------------------------ opiekun

  User? get user => _ready ? client.auth.currentUser : null;

  Future<void> sendLoginCode(String email) =>
      _guard(() => client.auth.signInWithOtp(email: email.trim(), shouldCreateUser: true));

  Future<void> verifyLoginCode(String email, String code) =>
      _guard(() => client.auth.verifyOTP(email: email.trim(), token: code.trim(), type: OtpType.email));

  Future<void> signInWithPassword(String email, String password) =>
      _guard(() => client.auth.signInWithPassword(email: email.trim(), password: password));

  /// Nowe konto opiekuna. Gdy w Supabase wyłączone jest „Confirm email”,
  /// od razu jest zalogowane; konto i tak czeka na zatwierdzenie przez administratora.
  Future<bool> signUp(String email, String password) async {
    final r = await _guard(() => client.auth.signUp(email: email.trim(), password: password));
    return r.session != null;
  }

  Future<void> changePassword(String password) =>
      _guard(() => client.auth.updateUser(UserAttributes(password: password)));

  Future<void> signOut() => _guard(() => client.auth.signOut());

  /// Czy sesja wymaga jeszcze kodu 2FA (aal1 → aal2).
  bool get needsMfa {
    final a = client.auth.mfa.getAuthenticatorAssuranceLevel();
    return a.nextLevel == AuthenticatorAssuranceLevels.aal2 && a.currentLevel != AuthenticatorAssuranceLevels.aal2;
  }

  Future<List<Factor>> totpFactors() async => (await _guard(() => client.auth.mfa.listFactors())).totp;

  Future<AuthMFAEnrollResponse> enrollTotp(String name) =>
      _guard(() => client.auth.mfa.enroll(factorType: FactorType.totp, issuer: 'quad', friendlyName: name));

  Future<void> verifyTotp(String factorId, String code) =>
      _guard(() => client.auth.mfa.challengeAndVerify(factorId: factorId, code: code.trim()));

  /// Wyłączenie 2FA zawsze wymaga aktualnego kodu: najpierw potwierdzamy
  /// sesję kodem (aal2), dopiero potem usuwamy czynnik. Serwer Supabase
  /// i tak nie pozwoli usunąć zweryfikowanego czynnika z sesji aal1.
  Future<void> disableTotp(String factorId, String code) async {
    await verifyTotp(factorId, code);
    await _guard(() => client.auth.mfa.unenroll(factorId));
  }

  Future<void> cancelEnrollment(String factorId) async {
    try {
      await client.auth.mfa.unenroll(factorId);
    } catch (_) {}
  }

  Future<EditorProfile?> profile() async {
    final u = user;
    if (u == null) return null;
    final rows = await _guard(() => client.from('editors').select().eq('user_id', u.id));
    if ((rows as List).isEmpty) return null;
    return EditorProfile.fromJson((rows.first as Map).cast<String, dynamic>());
  }

  Future<List<EditorProfile>> allEditors() async {
    final rows = await _guard(() => client.from('editors').select().order('created_at'));
    return [for (final r in rows as List) EditorProfile.fromJson((r as Map).cast<String, dynamic>())];
  }

  Future<void> setApproved(String userId, bool approved) =>
      _guard(() => client.from('editors').update({'approved': approved}).eq('user_id', userId));

  Future<void> setRequireMfa(String userId, bool v) =>
      _guard(() => client.from('editors').update({'require_mfa': v}).eq('user_id', userId));

  Future<List<ProgramInfo>> myPrograms() async {
    final rows = await _guard(() => client.from('programs').select().order('created_at'));
    return [for (final r in rows as List) ProgramInfo.fromJson((r as Map).cast<String, dynamic>())];
  }

  Future<ProgramInfo> createProgram({required String name, required String prefix, String? faculty, String? university}) async {
    final r = await _guard(() => client.rpc('create_program', params: {
          'p_name': name,
          'p_prefix': prefix,
          'p_faculty': faculty,
          'p_university': university,
        }));
    return ProgramInfo.fromJson((r as Map).cast<String, dynamic>());
  }

  Future<String> rotateCode(String programId) async =>
      await _guard(() => client.rpc('rotate_code', params: {'p_program': programId})) as String;

  Future<int> publish(String programId, Plan plan) async {
    final v = await _guard(() => client.rpc('publish_plan', params: {'p_program': programId, 'p_data': plan.toJson()}));
    return (v as num).toInt();
  }

  /// Ostatnio opublikowany plan kierunku (dla opiekuna).
  Future<Plan?> latestPublished(String programId) async {
    final rows = await _guard(() => client
        .from('plans')
        .select('data')
        .eq('program_id', programId)
        .order('version', ascending: false)
        .limit(1));
    if ((rows as List).isEmpty) return null;
    return Plan.fromJson(((rows.first as Map)['data'] as Map).cast<String, dynamic>());
  }

  Future<List<({String userId, String email, String role})>> programEditors(String programId) async {
    final rows = await _guard(() => client.rpc('program_editor_list', params: {'p_program': programId}));
    return [
      for (final r in rows as List)
        (userId: r['user_id'] as String, email: r['email'] as String, role: r['role'] as String),
    ];
  }

  Future<void> addEditor(String programId, String email) =>
      _guard(() => client.rpc('add_editor', params: {'p_program': programId, 'p_email': email.trim()}));

  Future<void> removeEditor(String programId, String userId) =>
      _guard(() => client.rpc('remove_editor', params: {'p_program': programId, 'p_user': userId}));
}

class EditorProfile {
  EditorProfile({required this.userId, required this.email, required this.approved, required this.isAdmin, required this.requireMfa});
  final String userId;
  final String email;
  final bool approved;
  final bool isAdmin;
  final bool requireMfa;

  factory EditorProfile.fromJson(Map<String, dynamic> j) => EditorProfile(
        userId: j['user_id'] as String,
        email: j['email'] as String,
        approved: j['approved'] as bool,
        isAdmin: j['is_admin'] as bool,
        requireMfa: (j['require_mfa'] as bool?) ?? false,
      );
}

class ProgramInfo {
  ProgramInfo({required this.id, required this.name, required this.code, required this.prefix, this.faculty, this.university});
  final String id;
  final String name;
  final String code;
  final String prefix;
  final String? faculty;
  final String? university;

  factory ProgramInfo.fromJson(Map<String, dynamic> j) => ProgramInfo(
        id: j['id'] as String,
        name: j['name'] as String,
        code: j['code'] as String,
        prefix: j['prefix'] as String,
        faculty: j['faculty'] as String?,
        university: j['university'] as String?,
      );
}

/// Kod kierunku: wielkość liter i myślniki nie mają znaczenia.
String normalizeCode(String s) => s.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
