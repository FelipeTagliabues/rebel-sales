import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/catalog_providers.dart';
import 'product_image.dart';

/// Lista provisória, só para conferir a carga. O catálogo completo é o passo 4.
class CatalogScreen extends ConsumerWidget {
  const CatalogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Catálogo')),
      body: ref
          .watch(productsProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) =>
                Center(child: Text('Erro ao abrir o catálogo: $error')),
            data: (products) => ListView(
              children: [
                ListTile(title: Text('${products.length} produtos')),
                for (final product in products)
                  ListTile(
                    leading: ProductImage(product.imagePath),
                    title: Text(product.name),
                    subtitle: Text(
                      '${product.code} · fardo com ${product.unitsPerPack}',
                    ),
                  ),
              ],
            ),
          ),
    );
  }
}
