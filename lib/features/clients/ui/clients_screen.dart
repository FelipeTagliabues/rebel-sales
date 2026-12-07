import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router.dart';
import 'client_list.dart';

class ClientsScreen extends StatelessWidget {
  const ClientsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Clientes')),
      body: ClientList(
        onSelected: (client) => context.push(Routes.editClient(client.id)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(Routes.newClient),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Novo cliente'),
      ),
    );
  }
}
