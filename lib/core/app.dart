import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'router.dart';
import 'theme.dart';

class RebelSalesApp extends ConsumerWidget {
  const RebelSalesApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Rebel Sales',
      theme: buildTheme(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
