import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/search_field.dart';
import '../../clients/ui/client_card.dart';
import '../data/admin_providers.dart';
import '../domain/admin_models.dart';
import '../domain/client_review.dart';
import 'admin_page.dart';
import 'admin_pickers.dart';

/// Clientes de todos os vendedores. Abre nos que aguardam aprovação quando há
/// algum; filtros por situação, vendedor e busca.
class AdminClientsScreen extends ConsumerStatefulWidget {
  const AdminClientsScreen({super.key});

  @override
  ConsumerState<AdminClientsScreen> createState() => _AdminClientsScreenState();
}

class _AdminClientsScreenState extends ConsumerState<AdminClientsScreen> {
  ClientTab? _tab;
  String? _sellerId;
  String _query = '';

  void _reload() => ref
    ..invalidate(adminClientsProvider)
    ..invalidate(teamProvider);

  @override
  Widget build(BuildContext context) {
    final clients = ref.watch(adminClientsProvider);
    final sellers = ref.watch(sellersProvider).value ?? const [];
    final names = ref.watch(memberNamesProvider).value ?? const {};

    return AdminPage(
      title: 'Clientes',
      actions: [
        IconButton(
          tooltip: 'Atualizar',
          icon: const Icon(Icons.refresh),
          onPressed: _reload,
        ),
      ],
      floatingAction: FloatingActionButton.extended(
        onPressed: () => context.push(Routes.adminNewClient),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Novo cliente'),
      ),
      body: AdminAsync(
        value: clients,
        onRetry: _reload,
        data: (all) {
          final pending = all
              .where((c) => c.status == ClientStatus.pending)
              .length;
          final tab = _tab ?? (pending > 0 ? ClientTab.pending : ClientTab.all);
          final shown = filterClients(
            all,
            tab: tab,
            sellerId: _sellerId,
            query: _query,
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  0,
                ),
                child: SearchField(
                  hint: 'Buscar por nome, cidade ou protocolo',
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                child: ChipRow(
                  children: [
                    for (final t in ClientTab.values)
                      ChoiceChip(
                        label: Text(
                          t == ClientTab.pending
                              ? '${t.label} ($pending)'
                              : t.label,
                        ),
                        selected: t == tab,
                        onSelected: (_) => setState(() => _tab = t),
                      ),
                    SellerFilter(
                      sellers: sellers,
                      selected: _sellerId,
                      onChanged: (id) => setState(() => _sellerId = id),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: shown.isEmpty
                    ? EmptyState(
                        icon: tab == ClientTab.pending
                            ? Icons.task_alt
                            : Icons.people_outline,
                        title: tab == ClientTab.pending
                            ? 'Nenhum cliente aguardando aprovação'
                            : 'Nenhum cliente com esses filtros',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          0,
                          AppSpacing.md,
                          // Espaço para o botão "Novo cliente" não cobrir.
                          AppSpacing.xl * 3,
                        ),
                        itemCount: shown.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.xs),
                        itemBuilder: (context, i) {
                          final c = shown[i];
                          return ClientCard(
                            businessName: c.businessName,
                            ownerName:
                                '${c.ownerName} · vendedor '
                                '${names[c.sellerId] ?? '—'}',
                            city: c.city,
                            protocol: c.protocol,
                            status: c.status.name,
                            onTap: () => context.push(Routes.adminClient(c.id)),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
