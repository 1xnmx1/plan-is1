import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

import '../core/models.dart';
import '../core/plan_diff.dart';
import '../core/xlsx_parser.dart';
import '../services/notifications.dart';
import 'backend.dart';
import 'local_store.dart';

enum AppStage { loading, needsProgram, needsGroup, ready }

/// Stan aplikacji studenta.
class AppState extends ChangeNotifier {
  AppState(this.store);

  final LocalStore store;
  final backend = Backend.instance;

  AppStage stage = AppStage.loading;
  Plan? plan;
  String? groupId;

  /// Komunikat do pokazania raz (np. „Plan się zmienił”).
  String? notice;

  /// Kod przestał działać: pokazujemy ostatni zapisany plan i prośbę o nowy kod.
  bool codeExpired = false;
  bool refreshing = false;

  Group? get group => groupId == null ? null : plan?.group(groupId!);
  String? get code => store.code;
  PlanSource? get source => store.source;

  ThemeMode get themeMode => switch (store.theme) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  Timer? _timer;

  Future<void> init({String? linkCode, String? linkGroup}) async {
    plan = store.plan;
    groupId = store.group;
    if (plan != null && groupId != null && plan!.group(groupId!) == null) groupId = null;
    _updateStage();

    if (linkCode != null && normalizeCode(linkCode) != normalizeCode(store.code ?? '')) {
      // link „otwórz na innym urządzeniu”: nowy kierunek i grupa
      final err = await enterCode(linkCode);
      if (err == null && linkGroup != null && plan?.group(linkGroup) != null) await chooseGroup(linkGroup);
    } else if (linkGroup != null && plan?.group(linkGroup) != null && groupId == null) {
      await chooseGroup(linkGroup);
    }

    unawaited(refresh());
    _timer = Timer.periodic(const Duration(hours: 3), (_) => refresh());
    unawaited(_rescheduleNotifications());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _updateStage() {
    stage = plan == null
        ? AppStage.needsProgram
        : group == null
            ? AppStage.needsGroup
            : AppStage.ready;
    notifyListeners();
  }

  /// Wpisany kod kierunku. Zwraca komunikat błędu albo null.
  Future<String?> enterCode(String raw) async {
    final code = raw.trim();
    if (normalizeCode(code).length < 4) return 'Kod jest za krótki. Wygląda np. tak: IS1-7KQM.';
    if (!backend.enabled) return 'Ta wersja aplikacji nie ma połączenia z serwerem. Otwórz plik planu (xlsx).';
    try {
      final r = await backend.fetchPlan(code);
      if (r == null) return 'Nie ma kierunku z kodem „$code”. Sprawdź, czy kod jest aktualny.';
      if (r.plan == null) return 'Kierunek „${r.programName}” nie opublikował jeszcze planu.';
      final keepGroup = groupId != null && r.plan!.group(groupId!) != null && normalizeCode(store.code ?? '') == normalizeCode(r.code);
      plan = r.plan!.copyWith(version: r.version, programName: r.programName);
      await store.savePlan(plan: plan!, source: PlanSource.code, code: r.code);
      await store.setLastCheck(DateTime.now());
      if (!keepGroup) {
        groupId = null;
        await store.setGroup(null);
      }
      codeExpired = false;
      _updateStage();
      return null;
    } on BackendException catch (e) {
      return 'Nie udało się połączyć z serwerem: ${e.message}';
    } catch (_) {
      return 'Brak połączenia z internetem. Spróbuj ponownie.';
    }
  }

  /// Plan wczytany z pliku xlsx na tym urządzeniu (bez serwera).
  Future<ParseResult> parseFile(Uint8List bytes, String programName, DateTime semesterStart) async =>
      compute(_parse, (bytes, programName, semesterStart));

  static ParseResult _parse((Uint8List, String, DateTime) a) =>
      XlsxPlanParser.parse(a.$1, programName: a.$2, semesterStart: a.$3);

  Future<void> useLocalPlan(Plan p) async {
    plan = p;
    groupId = null;
    codeExpired = false;
    await store.savePlan(plan: p, source: PlanSource.file);
    await store.setGroup(null);
    _updateStage();
  }

  Future<void> chooseGroup(String id) async {
    groupId = id;
    await store.setGroup(id);
    final pinned = [...store.pinned]..remove(id);
    await store.setPinned(pinned);
    _updateStage();
    unawaited(_rescheduleNotifications());
  }

  Future<void> togglePinned(String id) async {
    final p = [...store.pinned];
    p.contains(id) ? p.remove(id) : p.add(id);
    await store.setPinned(p);
    notifyListeners();
  }

  /// Zamienia bieżącą grupę z przypiętą (szybkie przełączanie w nagłówku).
  Future<void> switchTo(String id) async {
    final prev = groupId;
    groupId = id;
    await store.setGroup(id);
    final p = [...store.pinned]..remove(id);
    if (prev != null && prev != id) p.insert(0, prev);
    await store.setPinned(p);
    _updateStage();
    unawaited(_rescheduleNotifications());
  }

  Future<void> changeGroup() async {
    groupId = null;
    await store.setGroup(null);
    _updateStage();
  }

  /// „Wyloguj z kierunku”: czyści kod, grupę, plan i powiadomienia.
  Future<void> logout() async {
    await store.clearProgram();
    await Notifications.instance.cancelAll();
    plan = null;
    groupId = null;
    codeExpired = false;
    _updateStage();
  }

  /// Sprawdza, czy jest nowsza wersja planu.
  Future<void> refresh({bool manual = false}) async {
    final code = store.code;
    if (code == null || !backend.enabled || refreshing) return;
    refreshing = true;
    notifyListeners();
    try {
      final v = await backend.planVersion(code);
      if (v == null) {
        codeExpired = true;
      } else if (v > (plan?.version ?? 0)) {
        final r = await backend.fetchPlan(code);
        if (r?.plan != null) {
          final before = group;
          plan = r!.plan!.copyWith(version: r.version, programName: r.programName);
          await store.savePlan(plan: plan!, source: PlanSource.code, code: r.code);
          final n = changedLessons(before, group);
          if (groupId != null && plan!.group(groupId!) == null) {
            notice = 'Nowy plan nie ma już grupy $groupId. Wybierz grupę ponownie.';
            groupId = null;
            await store.setGroup(null);
          } else if (n > 0) {
            notice = 'Plan się zmienił: ${n == 1 ? '1 zmiana' : '$n zmian'} w Twojej grupie.';
            if (store.notify) unawaited(Notifications.instance.show('Zmiana planu', notice!));
          } else if (manual) {
            notice = 'Pobrano nową wersję planu. W Twojej grupie bez zmian.';
          }
          unawaited(_rescheduleNotifications());
        }
        codeExpired = false;
      } else {
        codeExpired = false;
        if (manual) notice = 'Masz najnowszy plan.';
      }
      await store.setLastCheck(DateTime.now());
    } catch (_) {
      if (manual) notice = 'Brak połączenia. Pokazuję zapisany plan.';
    } finally {
      refreshing = false;
      _updateStage();
    }
  }

  void clearNotice() {
    notice = null;
  }

  Future<void> setTheme(String v) async {
    await store.setTheme(v);
    notifyListeners();
  }

  Future<void> setShowSkipped(bool v) async {
    await store.setShowSkipped(v);
    notifyListeners();
  }

  Future<bool> setNotify(bool on) async {
    if (on && !await Notifications.instance.requestPermission()) return false;
    await store.setNotify(on);
    await _rescheduleNotifications();
    notifyListeners();
    return true;
  }

  Future<void> setNotifyMinutes(int m) async {
    await store.setNotifyMinutes(m);
    await _rescheduleNotifications();
    notifyListeners();
  }

  Future<void> _rescheduleNotifications() async {
    final n = Notifications.instance;
    if (!n.supported) return;
    if (!store.notify || plan == null || group == null) {
      await n.cancelAll();
      return;
    }
    await n.scheduleFor(plan!, group!, store.notifyMinutes);
  }
}
