import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/catalog/ui/catalog_screen.dart';
import '../features/clients/ui/client_form_screen.dart';
import '../features/clients/ui/clients_screen.dart';
import '../features/orders/ui/order_detail_screen.dart';
import '../features/orders/ui/order_editor_screen.dart';
import '../features/orders/ui/orders_screen.dart';
import 'ui/home_screen.dart';

abstract final class Routes {
  static const home = '/';
  static const newOrder = '/pedidos/novo';
  static const orders = '/pedidos';
  static String order(String id) => '/pedidos/ver/$id';
  static String editOrder(String id) => '/pedidos/editar/$id';
  static const catalog = '/catalogo';
  static const clients = '/clientes';
  static const newClient = '/clientes/novo';
  static String editClient(String id) => '/clientes/editar/$id';
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: Routes.home,
        builder: (context, state) => const HomeScreen(),
        routes: [
          // Aninhadas na Início para o "voltar" do Android funcionar.
          // "Novo pedido" fica fora da lista, para voltar direto à Início.
          GoRoute(
            path: 'pedidos/novo',
            builder: (context, state) => const OrderEditorScreen(),
          ),
          GoRoute(
            path: 'pedidos',
            builder: (context, state) => const OrdersScreen(),
            routes: [
              GoRoute(
                path: 'ver/:id',
                builder: (context, state) =>
                    OrderDetailScreen(orderId: state.pathParameters['id']!),
              ),
              GoRoute(
                path: 'editar/:id',
                builder: (context, state) =>
                    OrderEditorScreen(orderId: state.pathParameters['id']),
              ),
            ],
          ),
          GoRoute(
            path: 'catalogo',
            builder: (context, state) => const CatalogScreen(),
          ),
          GoRoute(
            path: 'clientes',
            builder: (context, state) => const ClientsScreen(),
            routes: [
              GoRoute(
                path: 'novo',
                builder: (context, state) => const ClientFormScreen(),
              ),
              GoRoute(
                path: 'editar/:id',
                builder: (context, state) =>
                    ClientFormScreen(clientId: state.pathParameters['id']),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
