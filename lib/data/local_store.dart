import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/models.dart';

/// Skąd pochodzi zapisany plan.
enum PlanSource { code, file }

/// Wszystko, co aplikacja pamięta na urządzeniu. Studenci nie mają kont,
/// więc to jedyne miejsce z ich wyborem.
class LocalStore {
  LocalStore(this._p);

  static Future<LocalStore> open() async => LocalStore(await SharedPreferences.getInstance());

  final SharedPreferences _p;

  static const _code = 'quad.code';
  static const _programName = 'quad.programName';
  static const _group = 'quad.group';
  static const _plan = 'quad.plan';
  static const _source = 'quad.source';
  static const _theme = 'quad.theme';
  static const _notify = 'quad.notify';
  static const _notifyMinutes = 'quad.notifyMinutes';
  static const _pinned = 'quad.pinned';
  static const _showSkipped = 'quad.showSkipped';
  static const _lastCheck = 'quad.lastCheck';

  String? get code => _p.getString(_code);
  String? get programName => _p.getString(_programName);
  String? get group => _p.getString(_group);
  PlanSource? get source => switch (_p.getString(_source)) {
        'code' => PlanSource.code,
        'file' => PlanSource.file,
        _ => null,
      };

  Plan? get plan {
    final s = _p.getString(_plan);
    if (s == null) return null;
    try {
      return Plan.fromJson(jsonDecode(s) as Map<String, dynamic>);
    } catch (_) {
      return null; // uszkodzony albo stary format: pobierzemy od nowa
    }
  }

  Future<void> savePlan({required Plan plan, required PlanSource source, String? code}) async {
    await _p.setString(_plan, jsonEncode(plan.toJson()));
    await _p.setString(_programName, plan.programName);
    await _p.setString(_source, source.name);
    if (code != null) {
      await _p.setString(_code, code);
    } else {
      await _p.remove(_code);
    }
  }

  Future<void> setGroup(String? id) async =>
      id == null ? await _p.remove(_group) : await _p.setString(_group, id);

  /// Wylogowanie z kierunku: czyści kod, grupę i zapisany plan.
  Future<void> clearProgram() async {
    for (final k in [_code, _programName, _group, _plan, _source, _pinned, _lastCheck]) {
      await _p.remove(k);
    }
  }

  /// 'system' | 'light' | 'dark'
  String get theme => _p.getString(_theme) ?? 'system';
  Future<void> setTheme(String v) => _p.setString(_theme, v);

  bool get notify => _p.getBool(_notify) ?? false;
  Future<void> setNotify(bool v) => _p.setBool(_notify, v);

  int get notifyMinutes => _p.getInt(_notifyMinutes) ?? 15;
  Future<void> setNotifyMinutes(int v) => _p.setInt(_notifyMinutes, v);

  bool get showSkipped => _p.getBool(_showSkipped) ?? false;
  Future<void> setShowSkipped(bool v) => _p.setBool(_showSkipped, v);

  /// Dodatkowe grupy przypięte do szybkiego przełączania.
  List<String> get pinned => _p.getStringList(_pinned) ?? const [];
  Future<void> setPinned(List<String> v) => _p.setStringList(_pinned, v);

  DateTime? get lastCheck {
    final s = _p.getString(_lastCheck);
    return s == null ? null : DateTime.tryParse(s);
  }

  Future<void> setLastCheck(DateTime t) => _p.setString(_lastCheck, t.toIso8601String());
}
