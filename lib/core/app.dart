import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'router.dart';
import 'sync/sync_runner.dart';
import 'theme/app_theme.dart';
import 'theme/theme_mode.dart';

class RebelSalesApp extends ConsumerWidget {
  const RebelSalesApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(syncRunnerProvider); // liga o envio quando há servidor
    return MaterialApp.router(
      title: 'Rebel Sales',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
