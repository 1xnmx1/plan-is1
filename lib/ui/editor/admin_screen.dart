import 'package:material_ui/material_ui.dart';

import '../../data/backend.dart';
import '../common/brand.dart';

/// Administrator: zatwierdza konta opiekunów i może wymagać od nich 2FA.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final b = Backend.instance;
  late Future<List<EditorProfile>> _list = b.allEditors();

  Future<void> _do(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      if (mounted) showSnack(context, e.toString());
    }
    setState(() => _list = b.allEditors());
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Opiekunowie')),
      body: FutureBuilder(
        future: _list,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data!;
          return Constrained(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Text('Zatwierdzaj tylko osoby, które znasz albo których tożsamość sprawdziłeś. '
                  'Reset 2FA po zgubieniu telefonu robi się w panelu Supabase: Authentication → Users → użytkownik → MFA factors.',
                  style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 12),
              for (final e in list)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(e.email, style: const TextStyle(fontWeight: FontWeight.w600))),
                        if (e.isAdmin) const Chip(label: Text('admin')),
                      ]),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Zatwierdzony'),
                        value: e.approved,
                        onChanged: e.isAdmin ? null : (v) => _do(() => b.setApproved(e.userId, v)),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Wymagaj 2FA'),
                        value: e.requireMfa,
                        onChanged: (v) => _do(() => b.setRequireMfa(e.userId, v)),
                      ),
                    ]),
                  ),
                ),
            ]),
          );
        },
      ),
    );
  }
}
