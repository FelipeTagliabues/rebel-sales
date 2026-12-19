import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/responsive.dart';
import '../../../core/ui/search_field.dart';
import '../../../core/ui/section_header.dart';
import '../data/catalog_providers.dart';
import '../domain/catalog.dart';
import 'product_card.dart';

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
    return ContentWidth(
      child: Column(
        children: [
          SearchField(
            hint: 'Buscar por nome ou código',
            onChanged: (value) => setState(() => _query = value),
          ),
          Expanded(
            child: ref
                .watch(catalogProvider)
                .when(
                  loading: () => const LoadingView(),
                  error: (error, stack) => EmptyState.error(
                    title: 'Não foi possível abrir o catálogo',
                    message: '$error',
                  ),
                  data: (sections) =>
                      _buildList(filterCatalog(sections, _query)),
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(List<CatalogSection> sections) {
    if (sections.isEmpty && _query.trim().isEmpty) {
      return const EmptyState(
        icon: Icons.cloud_download_outlined,
        title: 'O catálogo ainda não chegou.',
        message:
            'Ele é baixado sozinho quando o aparelho tem internet. Confira '
            'a conexão e espere um instante.',
      );
    }
    if (sections.isEmpty) {
      return const EmptyState(
        icon: Icons.search_off,
        title: 'Nenhum produto encontrado.',
        message: 'Confira o nome ou o código.',
      );
    }
    final entries = <Object>[
      for (final section in sections) ...[
        section.category,
        ...section.products,
      ],
    ];
    final onSelected = widget.onSelected;
    return ListView.builder(
      padding: const EdgeInsets.only(
        left: AppSpacing.md,
        right: AppSpacing.md,
        bottom: AppSpacing.md,
      ),
      itemCount: entries.length,
      itemBuilder: (context, index) => switch (entries[index]) {
        final Category category => SectionHeader(category.name),
        final Product product => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: ProductCard(
            name: product.name,
            code: product.code,
            description: product.description,
            unitPriceCents: product.unitPriceCents,
            unitsPerPack: product.unitsPerPack,
            imagePath: product.imagePath,
            onTap: onSelected == null ? null : () => onSelected(product),
          ),
        ),
        _ => const SizedBox.shrink(),
      },
    );
  }
}
