/// Caminhos das telas. Sem dependências, para os componentes usarem.
abstract final class Routes {
  static const home = '/';
  static const newOrder = '/pedidos/novo';

  /// Novo pedido já com o cliente escolhido (checklist da rota).
  static String newOrderFor(String clientId) =>
      '/pedidos/novo?cliente=$clientId';
  static const orders = '/pedidos';
  static String order(String id) => '/pedidos/ver/$id';
  static String editOrder(String id) => '/pedidos/editar/$id';
  static const catalog = '/catalogo';
  static const clients = '/clientes';
  static const newClient = '/clientes/novo';
  static const sync = '/sincronizacao';
  static String editClient(String id) => '/clientes/editar/$id';
  static const route = '/rota';
  static const settings = '/configuracoes';
  static const profile = '/perfil';

  /// Fora da sessão.
  static const starting = '/abrindo';
  static const login = '/entrar';
  static const ownerMismatch = '/aparelho-em-uso';

  /// Dentro da sessão, quando o servidor a invalidou (aninhada na Início).
  static const reauth = '/entrar-de-novo';

  /// Área da administradora: tudo começa com [admin].
  static const admin = '/admin';
  static const adminOrders = '/admin/pedidos';
  static String adminOrder(String id) => '/admin/pedidos/$id';

  /// Lista de pedidos já filtrada por cliente ou vendedor.
  static String adminOrdersFor({String? clientId, String? sellerId}) => Uri(
    path: adminOrders,
    queryParameters: {'cliente': ?clientId, 'vendedor': ?sellerId},
  ).toString();
  static String adminEditOrder(String id) => '/admin/pedidos/$id/editar';
  static const adminClients = '/admin/clientes';
  static const adminNewClient = '/admin/clientes/novo';
  static String adminClient(String id) => '/admin/clientes/$id';
  static String adminEditClient(String id) => '/admin/clientes/$id/editar';
  static const adminRoutes = '/admin/rotas';
  static String adminRoutesFor(String sellerId) => Uri(
    path: adminRoutes,
    queryParameters: {'vendedor': sellerId},
  ).toString();
  static const adminCatalog = '/admin/catalogo';
  static const adminTeam = '/admin/equipe';
  static String adminSeller(String id) => '/admin/equipe/$id';
  static const adminMore = '/admin/mais';
  static const adminProfile = '/admin/perfil';
  static const adminReauth = '/admin/entrar-de-novo';

  static bool isAdmin(String location) =>
      location == admin || location.startsWith('$admin/');
}
