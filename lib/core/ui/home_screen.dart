import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../router.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rebel Sales')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          _Shortcut(
            icon: Icons.add_shopping_cart,
            label: 'Novo pedido',
            route: Routes.newOrder,
          ),
          _Shortcut(
            icon: Icons.receipt_long_outlined,
            label: 'Pedidos',
            route: Routes.orders,
          ),
          _Shortcut(
            icon: Icons.inventory_2_outlined,
            label: 'Catálogo',
            route: Routes.catalog,
          ),
          _Shortcut(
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
  });

  final IconData icon;
  final String label;
  final String route;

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
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.go(route),
      ),
    );
  }
}
