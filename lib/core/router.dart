import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
import 'routes.dart';
import 'ui/home_screen.dart';
import 'ui/sync_screen.dart';

export 'routes.dart';

/// Para onde a sessão manda quem está em [location]; null se pode ficar.
@visibleForTesting
String? sessionRedirect(AsyncValue<SessionState> session, String location) {
  const outside = {Routes.starting, Routes.login, Routes.ownerMismatch};
  final String? target = switch (session.value) {
    SignedIn(:final needsReauth) =>
      // Dentro: nada de telas de fora; "entrar de novo" só se precisar.
      outside.contains(location) || (location == Routes.reauth && !needsReauth)
          ? Routes.home
          : null,
    SignedOut() => Routes.login,
    OwnerMismatch() => Routes.ownerMismatch,
    null => Routes.starting, // lendo o banco, ou erro
  };
  return target == location ? null : target;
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
            path: 'entrar-de-novo',
            builder: (context, state) => const LoginScreen(),
          ),
          GoRoute(
            path: 'sincronizacao',
            builder: (context, state) => const SyncScreen(),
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
