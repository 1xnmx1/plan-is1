import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../app.dart';
import '../../data/backend.dart';
import '../../data/local_store.dart';
import '../../services/notifications.dart';
import '../common/brand.dart';
import '../common/dates.dart';
import '../editor/editor_gate.dart';
import '../onboarding/code_screen.dart';
import '../onboarding/group_picker.dart';

/// Adres wersji web, na który prowadzi link „otwórz na innym urządzeniu”.
const webUrl = String.fromEnvironment('QUAD_WEB_URL', defaultValue: 'https://1xnmx1.github.io/quad/');

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final t = Theme.of(context);
    final plan = app.plan;
    final store = app.store;
    Widget section(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 6),
          child: Text(title, style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Ustawienia')),
      body: Constrained(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 40),
          children: [
            section('Kierunek'),
            ListTile(
              leading: const Icon(Icons.school_outlined),
              title: Text(plan?.programName ?? '–'),
              subtitle: Text(app.source == PlanSource.file
                  ? 'plan z pliku na tym urządzeniu'
                  : 'kod ${app.code ?? '–'}${plan == null ? '' : ' · wersja ${plan.version}'}'),
              trailing: app.code == null
                  ? null
                  : IconButton(
                      tooltip: 'Kopiuj kod',
                      icon: const Icon(Icons.copy_outlined),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: app.code!));
                        showSnack(context, 'Skopiowano kod ${app.code}');
                      },
                    ),
            ),
            ListTile(
              leading: const Icon(Icons.groups_outlined),
              title: const Text('Zmień grupę'),
              subtitle: Text('teraz: ${app.groupId ?? '–'}'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GroupPicker(asChange: true))),
            ),
            ListTile(
              leading: const Icon(Icons.push_pin_outlined),
              title: const Text('Przypięte grupy'),
              subtitle: Text(store.pinned.isEmpty ? 'brak, dodaj np. grupę znajomego' : store.pinned.join(', ')),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PinGroupScreen())),
            ),
            if (app.code != null)
              ListTile(
                leading: const Icon(Icons.qr_code_2),
                title: const Text('Otwórz na innym urządzeniu'),
                subtitle: const Text('kod QR z kierunkiem i grupą'),
                onTap: () => _shareSheet(context, app.code!, app.groupId),
              ),
            if (app.code != null && app.backend.enabled)
              ListTile(
                leading: const Icon(Icons.refresh),
                title: const Text('Sprawdź aktualizację planu'),
                subtitle: Text(store.lastCheck == null ? 'jeszcze nie sprawdzano' : 'ostatnio ${dm(store.lastCheck!)} o ${_hm(store.lastCheck!)}'),
                trailing: app.refreshing ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : null,
                onTap: () async {
                  await app.refresh(manual: true);
                  if (context.mounted && app.notice != null) {
                    showSnack(context, app.notice!);
                    app.clearNotice();
                  }
                },
              ),
            ListTile(
              leading: const Icon(Icons.swap_horiz),
              title: const Text('Zmień kierunek'),
              subtitle: const Text('wpisz inny kod'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CodeScreen(asChange: true))),
            ),
            ListTile(
              leading: Icon(Icons.logout, color: t.colorScheme.error),
              title: Text('Wyloguj z kierunku', style: TextStyle(color: t.colorScheme.error)),
              subtitle: const Text('usuwa kod, grupę i zapisany plan z tego urządzenia'),
              onTap: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('Wylogować z kierunku?'),
                    content: const Text('Usunę z tego urządzenia kod kierunku, wybraną grupę, zapisany plan i zaplanowane powiadomienia. Żeby wrócić, wpiszesz kod ponownie.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Anuluj')),
                      FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Wyloguj')),
                    ],
                  ),
                );
                if (ok == true) {
                  await app.logout();
                  if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                }
              },
            ),
            section('Wygląd'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'system', label: Text('Jak system')),
                  ButtonSegment(value: 'light', label: Text('Jasny')),
                  ButtonSegment(value: 'dark', label: Text('Ciemny')),
                ],
                selected: {store.theme},
                onSelectionChanged: (s) => app.setTheme(s.first),
              ),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.visibility_outlined),
              title: const Text('Pokazuj zajęcia z innych tygodni'),
              subtitle: const Text('wyszarzone, np. wykład, który w tym tygodniu się nie odbywa'),
              value: store.showSkipped,
              onChanged: app.setShowSkipped,
            ),
            if (Notifications.instance.supported) ...[
              section('Powiadomienia'),
              SwitchListTile(
                secondary: const Icon(Icons.notifications_outlined),
                title: const Text('Przypominaj przed zajęciami'),
                subtitle: const Text('z salą; także o zmianach w planie'),
                value: store.notify,
                onChanged: (v) async {
                  final ok = await app.setNotify(v);
                  if (!ok && context.mounted) showSnack(context, 'System nie pozwolił na powiadomienia. Włącz je w ustawieniach urządzenia.');
                },
              ),
              if (store.notify)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: Wrap(spacing: 8, children: [
                    for (final m in [5, 10, 15, 30, 60])
                      ChoiceChip(
                        label: Text(m == 60 ? '1 h przed' : '$m min przed'),
                        selected: store.notifyMinutes == m,
                        onSelected: (_) => app.setNotifyMinutes(m),
                      ),
                  ]),
                ),
            ],
            section('Inne'),
            if (app.backend.enabled || BackendConfig.configured)
              ListTile(
                leading: const Icon(Icons.admin_panel_settings_outlined),
                title: const Text('Dla opiekunów planu'),
                subtitle: const Text('wgrywanie i publikowanie planu kierunku'),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EditorGate())),
              ),
            ListTile(
              leading: const QuadMark(size: 24),
              title: const Text('O aplikacji'),
              subtitle: const Text('quad · autorzy: E0sy, 1xnmx1'),
              onTap: () => showAboutDialog(
                context: context,
                applicationName: 'quad',
                applicationIcon: const QuadMark(size: 40),
                children: const [Text('Plan zajęć Twojej grupy. Zawsze sprawdzaj zmiany w oficjalnym planie uczelni.')],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _hm(DateTime d) => '${d.hour}:${d.minute.toString().padLeft(2, '0')}';
}

Uri shareLink(String code, String? group) =>
    Uri.parse(webUrl).replace(queryParameters: {'k': code, 'g': ?group});

void _shareSheet(BuildContext context, String code, String? group) {
  final link = shareLink(code, group).toString();
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Zeskanuj na drugim urządzeniu', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: QrImageView(data: link, size: 220, backgroundColor: Colors.white),
          ),
          const SizedBox(height: 12),
          Text('Albo wpisz kod $code${group == null ? '' : ' i wybierz grupę $group'}.', textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.link),
            label: const Text('Kopiuj link'),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: link));
              Navigator.pop(ctx);
              showSnack(context, 'Skopiowano link');
            },
          ),
        ]),
      ),
    ),
  );
}
