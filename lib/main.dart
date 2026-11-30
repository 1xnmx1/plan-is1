import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/app_state.dart';
import 'data/backend.dart';
import 'data/local_store.dart';
import 'services/notifications.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Backend.instance.init();
  } catch (e) {
    debugPrint('quad: serwer niedostępny: $e');
  }
  final store = await LocalStore.open();
  if (store.notify) await Notifications.instance.init();

  // Link „otwórz na innym urządzeniu”: ...?k=IS1-7KQM&g=1-3-1
  final q = kIsWeb ? Uri.base.queryParameters : const <String, String>{};
  final state = AppState(store);
  await state.init(linkCode: q['k'], linkGroup: q['g']);
  runApp(QuadApp(state: state));
}
