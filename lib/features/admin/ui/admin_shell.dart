import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/routes.dart';

/// Destinos da área da administradora, na ordem em que aparecem.
enum AdminDestination {
  dashboard('Painel', Icons.insights_outlined, Icons.insights, Routes.admin),
  orders(
    'Pedidos',
    Icons.receipt_long_outlined,
    Icons.receipt_long,
    Routes.adminOrders,
  ),
  clients('Clientes', Icons.people_outline, Icons.people, Routes.adminClients),
  routes('Rotas', Icons.route_outlined, Icons.route, Routes.adminRoutes),
  catalog(
    'Catálogo',
    Icons.inventory_2_outlined,
    Icons.inventory_2,
    Routes.adminCatalog,
  ),
  team('Equipe', Icons.badge_outlined, Icons.badge, Routes.adminTeam),
  more('Mais', Icons.more_horiz, Icons.more_horiz, Routes.adminMore);

  const AdminDestination(this.label, this.icon, this.selectedIcon, this.route);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String route;

  /// Destino de um caminho da área (o mais específico vence).
  static AdminDestination of(String location) {
    if (location == Routes.adminProfile) return AdminDestination.more;
    for (final d in values.where((d) => d != dashboard)) {
      if (location == d.route || location.startsWith('${d.route}/')) return d;
    }
    return dashboard;
  }
}

/// Largura a partir da qual a navegação vira uma coluna à esquerda
/// (computador, tablet deitado).
const adminRailBreakpoint = 840.0;

/// Casca da área da administradora: coluna de navegação em tela larga e
/// barra inferior no celular (com Catálogo, Equipe e Perfil em "Mais").
class AdminShell extends StatelessWidget {
  const AdminShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  static const _wide = [
    AdminDestination.dashboard,
    AdminDestination.orders,
    AdminDestination.clients,
    AdminDestination.routes,
    AdminDestination.catalog,
    AdminDestination.team,
  ];

  static const _narrow = [
    AdminDestination.dashboard,
    AdminDestination.orders,
    AdminDestination.clients,
    AdminDestination.routes,
    AdminDestination.more,
  ];

  @override
  Widget build(BuildContext context) {
    final current = AdminDestination.of(location);
    final wide = MediaQuery.sizeOf(context).width >= adminRailBreakpoint;

    if (wide) {
      final shown = current == AdminDestination.more
          ? null
          : _wide.indexOf(current);
      return Scaffold(
        body: Row(
          children: [
            SafeArea(
              child: NavigationRail(
                selectedIndex: shown,
                labelType: NavigationRailLabelType.all,
                onDestinationSelected: (i) => context.go(_wide[i].route),
                trailing: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: IconButton(
                    tooltip: 'Meu perfil',
                    icon: const Icon(Icons.account_circle_outlined),
                    onPressed: () => context.go(Routes.adminProfile),
                  ),
                ),
                destinations: [
                  for (final d in _wide)
                    NavigationRailDestination(
                      icon: Icon(d.icon),
                      selectedIcon: Icon(d.selectedIcon),
                      label: Text(d.label),
                    ),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: child),
          ],
        ),
      );
    }

    final narrowCurrent = _narrow.contains(current)
        ? current
        : AdminDestination.more;
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _narrow.indexOf(narrowCurrent),
        onDestinationSelected: (i) {
          if (_narrow[i] != current) context.go(_narrow[i].route);
        },
        destinations: [
          for (final d in _narrow)
            NavigationDestination(
              icon: Icon(d.icon),
              selectedIcon: Icon(d.selectedIcon),
              label: d.label,
              tooltip: d.label,
            ),
        ],
      ),
    );
  }
}
