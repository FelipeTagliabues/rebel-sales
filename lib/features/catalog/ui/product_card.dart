import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_card.dart';
import 'product_image.dart';

/// Produto do catálogo: foto, nome, código, preço do fardo em destaque e o
/// da unidade embaixo.
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.name,
    required this.code,
    required this.description,
    required this.unitPriceCents,
    required this.unitsPerPack,
    this.imagePath,
    this.onTap,
  });

  final String name;
  final String code;
  final String description;
  final int unitPriceCents;
  final int unitsPerPack;
  final String? imagePath;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final muted = theme.colorScheme.onSurfaceVariant;

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.sm,
        children: [
          ProductImage(imagePath, size: AppSizes.productImage),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: text.titleMedium),
                Text(
                  description.isEmpty ? code : '$code · $description',
                  style: text.bodySmall?.copyWith(color: muted),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.xs,
                  children: [
                    Text(
                      formatCents(unitPriceCents * unitsPerPack),
                      style: text.titleMedium?.copyWith(
                        color: AppPalette.of(context).price,
                      ),
                    ),
                    Text(
                      'fardo com $unitsPerPack',
                      style: text.bodySmall?.copyWith(color: muted),
                    ),
                  ],
                ),
                Text(
                  '${formatCents(unitPriceCents)} a unidade',
                  style: text.bodySmall?.copyWith(color: muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
