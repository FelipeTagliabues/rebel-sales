import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../routes.dart';
import '../sync/sync_overview.dart';
import '../sync/sync_runner.dart';
import '../theme/app_tokens.dart';
import 'app_card.dart';
import 'status_chip.dart';

/// Chips da situação do envio: pendentes, em envio, com erro ou tudo enviado.
class SyncChips extends StatelessWidget {
  const SyncChips(this.overview, {super.key});

  final SyncOverview overview;

  @override
  Widget build(BuildContext context) {
    String count(int n, String one, String many) => '$n ${n == 1 ? one : many}';
    return Wrap(
      spacing: AppSpacing.xxs,
      runSpacing: AppSpacing.xxs,
      children: [
        if (overview.allSent)
          const StatusChip(
            label: 'Tudo enviado',
            tone: StatusTone.positive,
            icon: Icons.cloud_done_outlined,
          ),
        if (overview.waiting > 0)
          StatusChip(
            label: count(overview.waiting, 'pendente', 'pendentes'),
            tone: StatusTone.neutral,
            icon: Icons.cloud_upload_outlined,
          ),
        if (overview.sending > 0)
          StatusChip(
            label: '${overview.sending} em envio',
            tone: StatusTone.neutral,
            icon: Icons.sync,
          ),
        if (overview.withError > 0)
          StatusChip(
            label: count(overview.withError, 'com erro', 'com erro'),
            tone: StatusTone.negative,
            icon: Icons.error_outline,
          ),
      ],
    );
  }
}

/// "Última sincronização: 19/12/2026 14:32" ou "Ainda não sincronizou".
String lastSyncText(SyncOverview overview) {
  final last = overview.lastSyncAt;
  return last == null
      ? 'Ainda não sincronizou neste aparelho'
      : 'Última sincronização: ${formatDateTime(last)}';
}

/// Botão "Sincronizar agora". Some quando o app não tem servidor.
class SyncNowButton extends ConsumerWidget {
  const SyncNowButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runner = ref.watch(syncRunnerProvider);
    if (runner == null) return const SizedBox.shrink();
    final busy = ref.watch(syncActivityProvider);
    return OutlinedButton.icon(
      onPressed: busy ? null : () => runner.syncNow(),
      icon: busy
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.sync),
      label: Text(busy ? 'Sincronizando...' : 'Sincronizar agora'),
    );
  }
}

/// Resumo da sincronização na Início; toca para ver os detalhes.
class SyncCard extends ConsumerWidget {
  const SyncCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(syncOverviewProvider);
    final theme = Theme.of(context);
    return AppCard(
      mergeSemantics: false,
      onTap: () => context.push(Routes.sync),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.xs,
        children: [
          SyncChips(overview),
          const SendPendingButton(),
          Text(
            lastSyncText(overview),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Wrap(
            spacing: AppSpacing.xs,
            children: [
              const SyncNowButton(),
              TextButton(
                onPressed: () => context.push(Routes.sync),
                child: const Text('Ver detalhes'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Botão destacado "Enviar pedidos pendentes (N)", dentro do cartão de
/// sincronização da Início. Aparece só quando há o que enviar; com o envio
/// automático desligado, avisa que os pedidos só saem por ele.
class SendPendingButton extends ConsumerWidget {
  const SendPendingButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(syncOverviewProvider);
    final runner = ref.watch(syncRunnerProvider);
    if (overview.sendable == 0 && overview.sending == 0) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final cycling = ref.watch(syncActivityProvider);
    final busy = cycling || overview.sending > 0;
    final orders = overview.sendableOrders;
    final label = orders > 0
        ? 'Enviar pedidos pendentes ($orders)'
        : 'Enviar pendentes (${overview.sendable})';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.xxs,
      children: [
        FilledButton.icon(
          onPressed: busy || runner == null
              ? null
              : () => runner.sendPendingNow(),
          // Indicador girando só durante um ciclo; linha "enviando" que
          // sobrou mostra ícone parado.
          icon: cycling
              ? const SizedBox.square(
                  dimension: AppSizes.chipIcon,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(busy ? Icons.sync : Icons.cloud_upload_outlined),
          label: Text(busy ? 'Enviando...' : label),
        ),
        if (!overview.autoSend)
          Text(
            'Envio automático desligado: os pedidos só saem do aparelho por '
            'este botão.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
      ],
    );
  }
}
