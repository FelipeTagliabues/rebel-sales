import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/empty_state.dart';
import '../../auth/ui/account_widgets.dart';
import '../data/admin_gateway.dart';

/// Página da área da administradora: barra com título, conta e ações, e o
/// conteúdo limitado a [AppSizes.maxAdminWidth] e centralizado.
class AdminPage extends StatelessWidget {
  const AdminPage({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
    this.floatingAction,
    this.bottom,
  });

  final String title;
  final Widget body;
  final List<Widget> actions;
  final Widget? floatingAction;
  final PreferredSizeWidget? bottom;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [...actions, const AccountMenuButton()],
        bottom: bottom,
      ),
      floatingActionButton: floatingAction,
      body: Column(
        children: [
          const ReauthBanner(),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSizes.maxAdminWidth,
                ),
                child: body,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Mostra [data] de um carregamento do servidor: indicador enquanto carrega e,
/// se falhar, a mensagem com "Tentar de novo" (sem internet é o caso comum).
class AdminAsync<T> extends ConsumerWidget {
  const AdminAsync({
    super.key,
    required this.value,
    required this.onRetry,
    required this.data,
  });

  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T data) data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (value) {
      AsyncData(:final value) => data(value),
      AsyncError(:final error) => AdminErrorView(
        error: error,
        onRetry: onRetry,
      ),
      _ => const LoadingView(),
    };
  }
}

/// Falha ao falar com o servidor.
class AdminErrorView extends StatelessWidget {
  const AdminErrorView({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.cloud_off_outlined,
      title: 'Não foi possível falar com o servidor',
      message:
          '${describeAdminError(error)}\nA área da administradora precisa de '
          'internet.',
      action: OutlinedButton.icon(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh),
        label: const Text('Tentar de novo'),
      ),
    );
  }
}

/// Avisa o resultado de uma gravação no servidor.
void showAdminMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Roda uma gravação no servidor e avisa se falhar. Devolve se deu certo.
Future<bool> runAdminAction(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
}) async {
  try {
    await action();
    if (success != null && context.mounted) showAdminMessage(context, success);
    return true;
  } catch (error) {
    if (context.mounted) showAdminMessage(context, describeAdminError(error));
    return false;
  }
}
