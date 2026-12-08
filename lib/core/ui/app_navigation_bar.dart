import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../routes.dart';

/// Destinos da navegação inferior, na ordem em que aparecem.
enum AppDestination {
  home('Início', Icons.home_outlined, Icons.home, Routes.home),
  orders(
    'Pedidos',
    Icons.receipt_long_outlined,
    Icons.receipt_long,
    Routes.orders,
  ),
  newOrder(
    'Vender',
    Icons.add_shopping_cart_outlined,
    Icons.add_shopping_cart,
    Routes.newOrder,
  ),
  clients('Clientes', Icons.people_outline, Icons.people, Routes.clients),
  catalog(
    'Catálogo',
    Icons.inventory_2_outlined,
    Icons.inventory_2,
    Routes.catalog,
  );

  const AppDestination(this.label, this.icon, this.selectedIcon, this.route);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String route;
}

/// Barra de 5 destinos. Por padrão navega com `context.go`, que mantém a
/// Início embaixo da pilha: o "voltar" do Android sempre leva a ela.
class AppNavigationBar extends StatelessWidget {
  const AppNavigationBar({super.key, required this.current, this.onSelected});

  final AppDestination current;
  final ValueChanged<AppDestination>? onSelected;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: current.index,
      onDestinationSelected: (index) {
        final destination = AppDestination.values[index];
        if (destination == current) return;
        final onSelected = this.onSelected;
        onSelected == null
            ? context.go(destination.route)
            : onSelected(destination);
      },
      destinations: [
        for (final destination in AppDestination.values)
          NavigationDestination(
            icon: Icon(destination.icon),
            selectedIcon: Icon(destination.selectedIcon),
            label: destination.label,
            tooltip: destination == AppDestination.newOrder
                ? 'Novo pedido'
                : destination.label,
          ),
      ],
    );
  }
}
