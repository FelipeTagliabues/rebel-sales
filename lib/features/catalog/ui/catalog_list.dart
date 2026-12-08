import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/format.dart';
import '../data/catalog_providers.dart';
import '../domain/catalog.dart';
import 'product_image.dart';

/// Busca e lista por categoria. Com [onSelected], serve para escolher produto.
class CatalogList extends ConsumerStatefulWidget {
  const CatalogList({super.key, this.onSelected});

  final ValueChanged<Product>? onSelected;

  @override
  ConsumerState<CatalogList> createState() => _CatalogListState();
}

class _CatalogListState extends ConsumerState<CatalogList> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Buscar por nome ou código',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (value) => setState(() => _query = value),
          ),
        ),
        Expanded(
          child: ref
              .watch(catalogProvider)
              .when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stack) =>
                    Center(child: Text('Erro ao abrir o catálogo: $error')),
                data: (sections) => _buildList(filterCatalog(sections, _query)),
              ),
        ),
      ],
    );
  }

  Widget _buildList(List<CatalogSection> sections) {
    if (sections.isEmpty) {
      return const Center(child: Text('Nenhum produto encontrado.'));
    }
    final entries = <Object>[
      for (final section in sections) ...[
        section.category,
        ...section.products,
      ],
    ];
    return ListView.builder(
      itemCount: entries.length,
      itemBuilder: (context, index) => switch (entries[index]) {
        final Category category => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(
            category.name,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        final Product product => _ProductTile(product, widget.onSelected),
        _ => const SizedBox.shrink(),
      },
    );
  }
}

class _ProductTile extends StatelessWidget {
  const _ProductTile(this.product, this.onSelected);

  final Product product;
  final ValueChanged<Product>? onSelected;

  @override
  Widget build(BuildContext context) {
    final unit = formatCents(product.unitPriceCents);
    final pack = formatCents(product.unitPriceCents * product.unitsPerPack);
    final onSelected = this.onSelected;

    return ListTile(
      leading: ProductImage(product.imagePath),
      title: Text(product.name),
      subtitle: Text(
        [
          '${product.code} · ${product.description}',
          '$unit un. · $pack fardo com ${product.unitsPerPack}',
        ].join('\n'),
      ),
      isThreeLine: true,
      onTap: onSelected == null ? null : () => onSelected(product),
    );
  }
}
