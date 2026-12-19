/// Caminhos das telas. Sem dependências, para os componentes usarem.
abstract final class Routes {
  static const home = '/';
  static const newOrder = '/pedidos/novo';
  static const orders = '/pedidos';
  static String order(String id) => '/pedidos/ver/$id';
  static String editOrder(String id) => '/pedidos/editar/$id';
  static const catalog = '/catalogo';
  static const clients = '/clientes';
  static const newClient = '/clientes/novo';
  static const sync = '/sincronizacao';
  static String editClient(String id) => '/clientes/editar/$id';

  /// Fora da sessão.
  static const starting = '/abrindo';
  static const login = '/entrar';
  static const ownerMismatch = '/aparelho-em-uso';

  /// Dentro da sessão, quando o servidor a invalidou (aninhada na Início).
  static const reauth = '/entrar-de-novo';
}
