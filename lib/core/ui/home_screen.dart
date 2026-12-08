import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/clients/data/client_repository.dart';
import '../../features/orders/data/order_repository.dart';
import '../router.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(orderDraftProvider).value;
    final client = ref
        .watch(clientsProvider)
        .value
        ?.where((c) => c.id == draft?.clientId)
        .firstOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Rebel Sales')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Shortcut(
            icon: Icons.add_shopping_cart,
            label: 'Novo pedido',
            route: Routes.newOrder,
            note: draft == null
                ? null
                : 'Continuar rascunho'
                      '${client == null ? '' : ': ${client.businessName}'}',
          ),
          const _Shortcut(
            icon: Icons.receipt_long_outlined,
            label: 'Pedidos',
            route: Routes.orders,
          ),
          const _Shortcut(
            icon: Icons.inventory_2_outlined,
            label: 'Catálogo',
            route: Routes.catalog,
          ),
          const _Shortcut(
            icon: Icons.people_outline,
            label: 'Clientes',
            route: Routes.clients,
          ),
        ],
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.icon,
    required this.label,
    required this.route,
    this.note,
  });

  final IconData icon;
  final String label;
  final String route;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 12,
        ),
        leading: Icon(icon, size: 32),
        title: Text(label, style: Theme.of(context).textTheme.titleLarge),
        subtitle: note == null ? null : Text(note!),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.go(route),
      ),
    );
  }
}
