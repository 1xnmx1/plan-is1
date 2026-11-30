import 'package:material_ui/material_ui.dart';

import 'brand/quad_theme.dart';
import 'data/app_state.dart';
import 'ui/onboarding/code_screen.dart';
import 'ui/onboarding/group_picker.dart';
import 'ui/schedule/schedule_screen.dart';

/// Udostępnia stan aplikacji w drzewie widżetów.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

class QuadApp extends StatelessWidget {
  const QuadApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (context, _) => MaterialApp(
          title: 'quad',
          debugShowCheckedModeBanner: false,
          theme: quadTheme(Brightness.light),
          darkTheme: quadTheme(Brightness.dark),
          themeMode: state.themeMode,
          locale: const Locale('pl'),
          supportedLocales: const [Locale('pl')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: switch (state.stage) {
            AppStage.loading => const Scaffold(body: SizedBox()),
            AppStage.needsProgram => const CodeScreen(),
            AppStage.needsGroup => const GroupPicker(),
            AppStage.ready => const ScheduleScreen(),
          },
        ),
      ),
    );
  }
}
