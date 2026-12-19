import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/empty_state.dart';
import '../data/session_controller.dart';

/// Enquanto a sessão local é lida do banco (instante), ou se falhar.
class StartingScreen extends ConsumerWidget {
  const StartingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    return Scaffold(
      body: session.hasError
          ? const EmptyState.error(
              title: 'Não foi possível abrir o app',
              message: 'Feche e abra de novo.',
            )
          : const LoadingView(),
    );
  }
}
