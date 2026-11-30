import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/models.dart';
import '../core/schedule.dart';

/// Lokalne powiadomienia przed zajęciami. Bez serwera push: aplikacja planuje
/// je sama na najbliższe dni i odświeża przy każdym uruchomieniu.
class Notifications {
  Notifications._();
  static final instance = Notifications._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Na webie zaplanowanych powiadomień nie ma.
  bool get supported => !kIsWeb;

  static const _days = 10;

  Future<void> init() async {
    if (!supported || _ready) return;
    try {
      tzdata.initializeTimeZones();
      // Plany są dla polskich uczelni: godziny zajęć są w czasie warszawskim.
      tz.setLocalLocation(tz.getLocation('Europe/Warsaw'));
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@drawable/ic_stat_quad'),
          iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
          macOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
          linux: LinuxInitializationSettings(defaultActionName: 'Otwórz quad'),
          windows: WindowsInitializationSettings(
            appName: 'quad',
            appUserModelId: 'pl.quad.quad',
            guid: '6b1d2f0e-8c4a-4f6e-9b7d-2a51c3e8f901',
          ),
        ),
      );
      _ready = true;
    } catch (e) {
      debugPrint('quad: powiadomienia niedostępne: $e');
    }
  }

  /// Prosi system o zgodę. Zwraca false, gdy użytkownik odmówił.
  Future<bool> requestPermission() async {
    await init();
    if (!_ready) return false;
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.requestNotificationsPermission() ?? false;
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) return await ios.requestPermissions(alert: true, sound: true) ?? false;
    final mac = _plugin.resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>();
    if (mac != null) return await mac.requestPermissions(alert: true, sound: true) ?? false;
    return true;
  }

  Future<void> cancelAll() async {
    if (!_ready) return;
    await _plugin.cancelAll();
  }

  /// Planuje powiadomienia [minutesBefore] przed zajęciami grupy.
  Future<int> scheduleFor(Plan plan, Group group, int minutesBefore) async {
    await init();
    if (!_ready) return 0;
    await _plugin.cancelAll();
    final now = DateTime.now();
    var id = 0;
    for (final e in Schedule(plan, group).upcoming(now, _days)) {
      final at = e.startsAt.subtract(Duration(minutes: minutesBefore));
      if (!at.isAfter(now)) continue;
      final l = e.lesson;
      final when = tz.TZDateTime(tz.local, at.year, at.month, at.day, at.hour, at.minute);
      await _plugin.zonedSchedule(
        id: id++,
        scheduledDate: when,
        title: '${formatHm(l.start)} ${l.subject}',
        body: [
          l.type.label,
          if (l.room.isNotEmpty) l.room,
          if (e.status.name == 'uncertain') 'może się nie odbyć',
        ].join(' · '),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails('lessons', 'Zajęcia',
              channelDescription: 'Przypomnienia przed zajęciami', importance: Importance.high, priority: Priority.high),
          iOS: DarwinNotificationDetails(),
          macOS: DarwinNotificationDetails(),
          linux: LinuxNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
      if (id >= 60) break; // iOS pozwala na 64 zaplanowane
    }
    return id;
  }

  /// Jednorazowe powiadomienie, np. o zmianie planu.
  Future<void> show(String title, String body) async {
    await init();
    if (!_ready) return;
    await _plugin.show(
      id: 900,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails('changes', 'Zmiany planu', importance: Importance.defaultImportance),
      ),
    );
  }
}
