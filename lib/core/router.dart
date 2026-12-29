import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/admin/ui/admin_catalog_screen.dart';
import '../features/admin/ui/admin_client_detail_screen.dart';
import '../features/admin/ui/admin_client_form_screen.dart';
import '../features/admin/ui/admin_clients_screen.dart';
import '../features/admin/ui/admin_more_screen.dart';
import '../features/admin/ui/admin_order_detail_screen.dart';
import '../features/admin/ui/admin_order_edit_screen.dart';
import '../features/admin/ui/admin_orders_screen.dart';
import '../features/admin/ui/admin_routes_screen.dart';
import '../features/admin/ui/admin_shell.dart';
import '../features/admin/ui/dashboard_screen.dart';
import '../features/admin/ui/seller_screen.dart';
import '../features/admin/ui/team_screen.dart';
import '../features/auth/data/session_controller.dart';
import '../features/auth/ui/login_screen.dart';
import '../features/auth/ui/owner_mismatch_screen.dart';
import '../features/auth/ui/starting_screen.dart';
import '../features/catalog/ui/catalog_screen.dart';
import '../features/clients/ui/client_form_screen.dart';
import '../features/clients/ui/clients_screen.dart';
import '../features/orders/ui/order_detail_screen.dart';
import '../features/orders/ui/order_editor_screen.dart';
import '../features/orders/ui/orders_screen.dart';
import '../features/profile/ui/profile_screen.dart';
import '../features/routes/ui/route_screen.dart';
import '../features/settings/ui/settings_screen.dart';
import 'routes.dart';
import 'ui/home_screen.dart';
import 'ui/sync_screen.dart';

export 'routes.dart';

/// Para onde a sessão manda quem está em [location]; null se pode ficar.
///
/// Dentro, cada papel tem a sua área: o vendedor em `/`, a administradora em
/// `/admin`. Quem tenta abrir a área do outro volta para o início da sua.
@visibleForTesting
String? sessionRedirect(AsyncValue<SessionState> session, String location) {
  final String? target = switch (session.value) {
    SignedIn(:final needsReauth, :final isAdmin) => _insideTarget(
      location,
      isAdmin: isAdmin,
      needsReauth: needsReauth,
    ),
    SignedOut() => Routes.login,
    OwnerMismatch() => Routes.ownerMismatch,
    null => Routes.starting, // lendo o banco, ou erro
  };
  return target == location ? null : target;
}

String? _insideTarget(
  String location, {
  required bool isAdmin,
  required bool needsReauth,
}) {
  const outside = {Routes.starting, Routes.login, Routes.ownerMismatch};
  final home = isAdmin ? Routes.admin : Routes.home;
  final reauth = isAdmin ? Routes.adminReauth : Routes.reauth;
  if (outside.contains(location)) return home;
  if (Routes.isAdmin(location) != isAdmin) return home;
  // "Entrar de novo" só se precisar.
  if (location == reauth && !needsReauth) return home;
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final session = ValueNotifier(ref.read(sessionProvider));
  ref
    ..listen(sessionProvider, (_, next) => session.value = next)
    ..onDispose(session.dispose);

  final router = GoRouter(
    refreshListenable: session,
    redirect: (context, state) =>
        sessionRedirect(session.value, state.matchedLocation),
    routes: [
      GoRoute(
        path: Routes.starting,
        builder: (context, state) => const StartingScreen(),
      ),
      GoRoute(
        path: Routes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: Routes.ownerMismatch,
        builder: (context, state) => const OwnerMismatchScreen(),
      ),
      GoRoute(
        path: Routes.home,
        builder: (context, state) => const HomeScreen(),
        routes: [
          // Aninhadas na Início para o "voltar" do Android funcionar.
          // "Novo pedido" fica fora da lista, para voltar direto à Início.
          GoRoute(
            path: 'pedidos/novo',
            builder: (context, state) => OrderEditorScreen(
              initialClientId: state.uri.queryParameters['cliente'],
            ),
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
            path: 'entrar-de-novo',
            builder: (context, state) => const LoginScreen(),
          ),
          GoRoute(
            path: 'sincronizacao',
            builder: (context, state) => const SyncScreen(),
          ),
          GoRoute(
            path: 'configuracoes',
            builder: (context, state) => const SettingsScreen(),
          ),
          GoRoute(
            path: 'rota',
            builder: (context, state) => const RouteScreen(),
          ),
          GoRoute(
            path: 'perfil',
            builder: (context, state) => const ProfileScreen(),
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
      ShellRoute(
        builder: (context, state, child) =>
            AdminShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(
            path: Routes.admin,
            builder: (context, state) => const DashboardScreen(),
            routes: [
              GoRoute(
                path: 'pedidos',
                builder: (context, state) => AdminOrdersScreen(
                  sellerId: state.uri.queryParameters['vendedor'],
                  clientId: state.uri.queryParameters['cliente'],
                ),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => AdminOrderDetailScreen(
                      orderId: state.pathParameters['id']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'editar',
                        builder: (context, state) => AdminOrderEditScreen(
                          orderId: state.pathParameters['id']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              GoRoute(
                path: 'clientes',
                builder: (context, state) => const AdminClientsScreen(),
                routes: [
                  GoRoute(
                    path: 'novo',
                    builder: (context, state) => const AdminClientFormScreen(),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => AdminClientDetailScreen(
                      clientId: state.pathParameters['id']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'editar',
                        builder: (context, state) => AdminClientFormScreen(
                          clientId: state.pathParameters['id'],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              GoRoute(
                path: 'rotas',
                builder: (context, state) => AdminRoutesScreen(
                  sellerId: state.uri.queryParameters['vendedor'],
                ),
              ),
              GoRoute(
                path: 'catalogo',
                builder: (context, state) => const AdminCatalogScreen(),
              ),
              GoRoute(
                path: 'equipe',
                builder: (context, state) => const TeamScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (context, state) =>
                        SellerScreen(sellerId: state.pathParameters['id']!),
                  ),
                ],
              ),
              GoRoute(
                path: 'mais',
                builder: (context, state) => const AdminMoreScreen(),
              ),
              GoRoute(
                path: 'perfil',
                builder: (context, state) => const ProfileScreen(),
              ),
              GoRoute(
                path: 'entrar-de-novo',
                builder: (context, state) => const LoginScreen(),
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
