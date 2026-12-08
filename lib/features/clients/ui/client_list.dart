import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../data/client_repository.dart';
import '../domain/client_input.dart';
import 'client_tile.dart';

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
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Buscar cliente, cidade ou protocolo',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (value) => setState(() => _query = value),
          ),
        ),
        Expanded(
          child: ref
              .watch(clientsProvider)
              .when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stack) =>
                    Center(child: Text('Erro ao abrir os clientes: $error')),
                data: _buildList,
              ),
        ),
      ],
    );
  }

  Widget _buildList(List<Client> all) {
    final clients = filterClients(all, _query);
    if (clients.isEmpty) {
      return Center(
        child: Text(
          all.isEmpty ? 'Nenhum cliente ainda.' : 'Nenhum cliente encontrado.',
        ),
      );
    }
    return ListView.builder(
      // Espaço para o botão flutuante não cobrir o último.
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: clients.length,
      itemBuilder: (context, index) => ClientTile(
        clients[index],
        onTap: () => widget.onSelected(clients[index]),
      ),
    );
  }
}
