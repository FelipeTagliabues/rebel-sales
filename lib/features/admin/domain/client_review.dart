import '../../../core/format.dart';
import 'admin_models.dart';

// Regras puras da aprovação de clientes.

String _digits(String text) => text.replaceAll(RegExp(r'\D'), '');

/// Clientes do mesmo vendedor que podem ser o mesmo estabelecimento: nome
/// parecido (um contém o outro, sem acentos) ou mesmo telefone. Ignora
/// mesclados e o próprio cliente.
List<AdminClient> possibleDuplicates(
  AdminClient client,
  Iterable<AdminClient> all,
) {
  final name = normalizeForSearch(client.businessName);
  final phone = _digits(client.phone);
  return [
    for (final other in all)
      if (other.id != client.id &&
          other.sellerId == client.sellerId &&
          other.status != ClientStatus.merged &&
          (_similar(name, normalizeForSearch(other.businessName)) ||
              (phone.length >= 8 && _digits(other.phone) == phone)))
        other,
  ];
}

bool _similar(String a, String b) =>
    a.isNotEmpty && b.isNotEmpty && (a.contains(b) || b.contains(a));

/// Filtro da lista de clientes da administradora.
enum ClientTab {
  pending('Aguardando'),
  approved('Aprovados'),
  rejected('Recusados'),
  all('Todos');

  const ClientTab(this.label);

  final String label;

  bool accepts(AdminClient c) => switch (this) {
    pending => c.status == ClientStatus.pending,
    approved => c.status == ClientStatus.approved,
    rejected => c.status == ClientStatus.rejected,
    all => c.status != ClientStatus.merged,
  };
}

/// Clientes da aba, do vendedor (null = todos) e da busca, em ordem de nome.
List<AdminClient> filterClients(
  Iterable<AdminClient> all, {
  required ClientTab tab,
  String? sellerId,
  String query = '',
}) {
  final q = normalizeForSearch(query);
  return all
      .where(
        (c) =>
            tab.accepts(c) &&
            (sellerId == null || c.sellerId == sellerId) &&
            (q.isEmpty ||
                normalizeForSearch(
                  '${c.businessName} ${c.ownerName} ${c.city} ${c.protocol}',
                ).contains(q)),
      )
      .toList()
    ..sort((a, b) => compareNames(a.businessName, b.businessName));
}

/// Destinos possíveis de uma mesclagem: do mesmo vendedor, nem o próprio, nem
/// mesclados, nem recusados.
List<AdminClient> mergeTargets(AdminClient source, Iterable<AdminClient> all) =>
    [
      for (final c in all)
        if (c.id != source.id &&
            c.sellerId == source.sellerId &&
            c.status != ClientStatus.merged &&
            c.status != ClientStatus.rejected)
          c,
    ];
