import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router.dart';
import '../../../core/ui/app_navigation_bar.dart';
import '../../../core/ui/bottom_action_bar.dart';
import '../../../core/ui/buttons.dart';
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
      bottomNavigationBar: BottomActionBar(
        action: PrimaryButton(
          label: 'Novo cliente',
          icon: Icons.person_add_alt,
          onPressed: () => context.push(Routes.newClient),
        ),
        navigation: const AppNavigationBar(current: AppDestination.clients),
      ),
    );
  }
}
