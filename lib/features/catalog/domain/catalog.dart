import '../../../core/database/app_database.dart';
import '../../../core/format.dart';

class CatalogSection {
  const CatalogSection(this.category, this.products);

  final Category category;
  final List<Product> products;
}

/// Filtra por nome ou código e descarta categorias que ficarem vazias.
List<CatalogSection> filterCatalog(
  List<CatalogSection> sections,
  String query,
) {
  final term = normalizeForSearch(query);
  if (term.isEmpty) return sections;

  bool matches(Product product) =>
      normalizeForSearch(product.name).contains(term) ||
      normalizeForSearch(product.code).contains(term);

  return [
    for (final section in sections)
      if (section.products.any(matches))
        CatalogSection(
          section.category,
          section.products.where(matches).toList(),
        ),
  ];
}
