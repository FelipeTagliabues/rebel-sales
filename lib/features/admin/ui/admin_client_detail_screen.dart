import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_card.dart';
import '../../../core/ui/confirm_dialog.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/section_header.dart';
import '../../clients/ui/client_card.dart';
import '../data/admin_gateway.dart';
import '../data/admin_providers.dart';
import '../domain/admin_models.dart';
import '../domain/client_review.dart';
import 'admin_orders_screen.dart';
import 'admin_page.dart';
import 'admin_pickers.dart';

/// Cliente no servidor: dados, situação e as decisões da administradora
/// (aprovar, recusar, mesclar). Nada é apagado: recusado continua com os
/// pedidos; mesclado passa pedidos e paradas de rota para o outro cliente.
class AdminClientDetailScreen extends ConsumerWidget {
  const AdminClientDetailScreen({super.key, required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clients = ref.watch(adminClientsProvider);
    void retry() => ref
      ..invalidate(adminClientsProvider)
      ..invalidate(teamProvider);

    return AdminPage(
      title: 'Cliente',
      body: AdminAsync(
        value: clients,
        onRetry: retry,
        data: (all) {
          final client = all.where((c) => c.id == clientId).firstOrNull;
          if (client == null) {
            return const EmptyState(
              icon: Icons.person_off_outlined,
              title: 'Cliente não encontrado',
            );
          }
          return _Detail(client: client, all: all);
        },
      ),
    );
  }
}

class _Detail extends ConsumerWidget {
  const _Detail({required this.client, required this.all});

  final AdminClient client;
  final List<AdminClient> all;

  void _refresh(WidgetRef ref) => ref
    ..invalidate(adminClientsProvider)
    ..invalidate(adminOrdersProvider);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final names = ref.watch(memberNamesProvider).value ?? const {};
    final orders = ref.watch(
      adminOrdersProvider(OrderFilter(clientId: client.id)),
    );
    final duplicates = possibleDuplicates(client, all);
    final target = all.where((c) => c.id == client.mergedInto).firstOrNull;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final isMerged = client.status == ClientStatus.merged;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        ClientCard(
          businessName: client.businessName,
          ownerName: client.ownerName,
          city: client.city,
          protocol: client.protocol,
          status: client.status.name,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Vendedor: ${names[client.sellerId] ?? '—'} · '
          'Situação: ${client.status.label}',
          style: muted,
        ),
        Text(
          [
            '${client.street}, ${client.number}',
            ?client.neighborhood,
            [client.city, ?client.state].join('/'),
            'Telefone ${client.phone}',
          ].join(' · '),
          style: muted,
        ),
        if (client.notes case final notes?) Text(notes, style: muted),
        if (isMerged) ...[
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Text(
              'Mesclado em ${target?.businessName ?? 'outro cliente'}: os '
              'pedidos e as paradas de rota passaram para ele.',
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        if (!isMerged)
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              if (client.status != ClientStatus.approved)
                FilledButton.icon(
                  onPressed: () => _setStatus(
                    context,
                    ref,
                    ClientStatus.approved,
                    'Cliente aprovado.',
                  ),
                  icon: const Icon(Icons.check),
                  label: const Text('Aprovar'),
                ),
              if (client.status != ClientStatus.rejected)
                OutlinedButton.icon(
                  onPressed: () => _reject(context, ref),
                  icon: const Icon(Icons.block),
                  label: const Text('Recusar'),
                ),
              OutlinedButton.icon(
                onPressed: () => _merge(context, ref),
                icon: const Icon(Icons.merge_type),
                label: const Text('Mesclar com outro'),
              ),
              OutlinedButton.icon(
                onPressed: () =>
                    context.push(Routes.adminEditClient(client.id)),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Editar dados'),
              ),
            ],
          ),
        if (duplicates.isNotEmpty && !isMerged) ...[
          const SectionHeader('Pode ser o mesmo cliente'),
          Text(
            'Mesmo vendedor e nome ou telefone parecido. Se for o mesmo, use '
            '"Mesclar com outro".',
            style: muted,
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final d in duplicates)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: ClientCard(
                businessName: d.businessName,
                ownerName: '${d.ownerName} · ${d.phone}',
                city: d.city,
                protocol: d.protocol,
                status: d.status.name,
                onTap: () => context.push(Routes.adminClient(d.id)),
              ),
            ),
        ],
        SectionHeader(
          'Pedidos',
          trailing: TextButton(
            onPressed: () =>
                context.push(Routes.adminOrdersFor(clientId: client.id)),
            child: const Text('Ver todos'),
          ),
        ),
        switch (orders) {
          AsyncData(:final value) when value.isEmpty => Text(
            'Nenhum pedido deste cliente.',
            style: muted,
          ),
          AsyncData(:final value) => Column(
            spacing: AppSpacing.xs,
            children: [
              for (final order in value.take(5))
                AdminOrderTile(
                  order: order,
                  client: client,
                  onTap: () => context.push(Routes.adminOrder(order.id)),
                ),
            ],
          ),
          AsyncError() => Text(
            'Não foi possível ler os pedidos.',
            style: muted,
          ),
          _ => const LoadingView(),
        },
      ],
    );
  }

  Future<void> _setStatus(
    BuildContext context,
    WidgetRef ref,
    ClientStatus status,
    String success,
  ) async {
    final ok = await runAdminAction(
      context,
      () => ref.read(adminGatewayProvider).setClientStatus(client.id, status),
      success: success,
    );
    if (ok) _refresh(ref);
  }

  Future<void> _reject(BuildContext context, WidgetRef ref) async {
    final ok = await confirm(
      context,
      title: 'Recusar ${client.businessName}?',
      message:
          'Os pedidos deste cliente não são apagados: ficam marcados com '
          '"Cliente recusado", e você pode trocar o cliente de cada pedido ou '
          'mesclar este cliente com o certo. Dá para aprovar depois.',
      action: 'Recusar',
    );
    if (!ok || !context.mounted) return;
    await _setStatus(context, ref, ClientStatus.rejected, 'Cliente recusado.');
  }

  Future<void> _merge(BuildContext context, WidgetRef ref) async {
    final targets = mergeTargets(client, all);
    final target = await pickAdminClient(
      context,
      targets,
      title: 'Mesclar ${client.businessName} em…',
    );
    if (target == null || !context.mounted) return;
    final ok = await confirm(
      context,
      title: 'Mesclar em ${target.businessName}?',
      message:
          'Os pedidos e as paradas de rota de ${client.businessName} passam '
          'para ${target.businessName} (${target.protocol}). '
          '${client.businessName} fica marcado como mesclado e some das '
          'listas do vendedor. Não dá para desfazer pelo app.',
      action: 'Mesclar',
    );
    if (!ok || !context.mounted) return;
    final done = await runAdminAction(
      context,
      () => ref.read(adminGatewayProvider).mergeClients(client.id, target.id),
      success: 'Clientes mesclados.',
    );
    if (done && context.mounted) {
      _refresh(ref);
      context.pushReplacement(Routes.adminClient(target.id));
    }
  }
}
