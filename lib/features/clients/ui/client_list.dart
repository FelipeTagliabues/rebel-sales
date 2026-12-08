import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/responsive.dart';
import '../../../core/ui/search_field.dart';
import '../data/client_repository.dart';
import '../domain/client_input.dart';
import 'client_view.dart';

/// Busca e lista de clientes.
class ClientList extends ConsumerStatefulWidget {
  const ClientList({super.key, required this.onSelected});

  final ValueChanged<Client> onSelected;

  @override
  ConsumerState<ClientList> createState() => _ClientListState();
}

class _ClientListState extends ConsumerState<ClientList> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    return ContentWidth(
      child: Column(
        children: [
          SearchField(
            hint: 'Buscar cliente, cidade ou protocolo',
            onChanged: (value) => setState(() => _query = value),
          ),
          Expanded(
            child: ref
                .watch(clientsProvider)
                .when(
                  loading: () => const LoadingView(),
                  error: (error, stack) => EmptyState.error(
                    title: 'Não foi possível abrir os clientes',
                    message: '$error',
                  ),
                  data: _buildList,
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(List<Client> all) {
    final clients = filterClients(all, _query);
    if (clients.isEmpty) {
      return all.isEmpty
          ? const EmptyState(
              icon: Icons.people_outline,
              title: 'Nenhum cliente ainda.',
              message: 'Toque em "Novo cliente" para cadastrar o primeiro.',
            )
          : const EmptyState(
              icon: Icons.search_off,
              title: 'Nenhum cliente encontrado.',
              message: 'Confira o nome, a cidade ou o protocolo.',
            );
    }
    return ListView.separated(
      padding: const EdgeInsets.only(
        left: AppSpacing.md,
        right: AppSpacing.md,
        top: AppSpacing.xs,
        bottom: AppSpacing.md,
      ),
      itemCount: clients.length,
      separatorBuilder: (context, index) =>
          const SizedBox(height: AppSpacing.xs),
      itemBuilder: (context, index) => ClientView(
        clients[index],
        onTap: () => widget.onSelected(clients[index]),
      ),
    );
  }
}
