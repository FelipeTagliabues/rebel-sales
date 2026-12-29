import '../../../core/format.dart';
import 'admin_models.dart';

// Regras puras do catálogo editado pela administradora.

/// Erros do formulário de produto, por campo; vazio se pode salvar.
Map<String, String> productProblems({
  required String id,
  required String code,
  required String name,
  required String? categoryId,
  required String unitsPerPack,
  required String unitPrice,
  required Iterable<AdminProduct> others,
}) {
  final problems = <String, String>{};
  final trimmedCode = code.trim();
  if (trimmedCode.isEmpty) {
    problems['code'] = 'Informe o código';
  } else if (others.any(
    (p) =>
        p.id != id && p.code.trim().toLowerCase() == trimmedCode.toLowerCase(),
  )) {
    problems['code'] = 'Já existe um produto com esse código';
  }
  if (name.trim().isEmpty) problems['name'] = 'Informe o nome';
  if (categoryId == null) problems['category'] = 'Escolha a categoria';
  final units = int.tryParse(unitsPerPack.trim());
  if (units == null || units < 1) {
    problems['units'] = 'Número inteiro, 1 ou mais';
  }
  if (parseCents(unitPrice) == null) problems['price'] = 'Preço inválido';
  return problems;
}

/// Categorias ativas em ordem de exibição (como o vendedor vê).
List<AdminCategory> orderedCategories(Iterable<AdminCategory> all) =>
    all.where((c) => c.deletedAt == null).toList()..sort((a, b) {
      final bySort = a.sortOrder.compareTo(b.sortOrder);
      return bySort != 0 ? bySort : compareNames(a.name, b.name);
    });

/// Produtos ativos da categoria: com eles, a categoria não pode sair (no
/// aparelho do vendedor, produto de categoria excluída some do catálogo).
int activeProductsIn(String categoryId, Iterable<AdminProduct> products) =>
    products.where((p) => p.categoryId == categoryId && p.active).length;

/// Novas ordens ao trocar a categoria de lugar com a vizinha: devolve só as
/// que mudaram, numeradas 10, 20, 30...
List<AdminCategory> moveCategory(
  List<AdminCategory> ordered,
  String id,
  int delta,
) {
  final from = ordered.indexWhere((c) => c.id == id);
  final to = from + delta;
  if (from < 0 || to < 0 || to >= ordered.length) return const [];
  final list = [...ordered];
  list.insert(to, list.removeAt(from));
  return [
    for (var i = 0; i < list.length; i++)
      if (list[i].sortOrder != (i + 1) * 10)
        AdminCategory(
          id: list[i].id,
          name: list[i].name,
          sortOrder: (i + 1) * 10,
        ),
  ];
}

/// Produtos da busca (nome ou código), ativos ou todos.
List<AdminProduct> filterProducts(
  Iterable<AdminProduct> all, {
  String query = '',
  bool includeInactive = false,
}) {
  final q = normalizeForSearch(query);
  return all
      .where(
        (p) =>
            (includeInactive || p.active) &&
            (q.isEmpty ||
                normalizeForSearch('${p.name} ${p.code}').contains(q)),
      )
      .toList()
    ..sort((a, b) => compareNames(a.name, b.name));
}
