import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_tokens.dart';

/// Foto do produto: asset do app ou arquivo baixado.
class ProductImage extends StatelessWidget {
  const ProductImage(this.path, {super.key, this.size = AppSizes.productImage});

  final String? path;
  final double size;

  @override
  Widget build(BuildContext context) {
    final path = this.path;
    if (path == null) return _placeholder(context);

    return ClipRRect(
      borderRadius: AppRadius.small,
      child: Image(
        // Decodifica já no tamanho da tela, para poupar memória.
        image: ResizeImage(
          productImageProvider(path),
          width: (size * MediaQuery.devicePixelRatioOf(context)).round(),
        ),
        width: size,
        height: size,
        fit: BoxFit.cover,
        // O nome do produto vem logo ao lado: a foto é decorativa.
        excludeFromSemantics: true,
        errorBuilder: (context, error, stack) => _placeholder(context),
      ),
    );
  }

  Widget _placeholder(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Icon(
        Icons.image_not_supported_outlined,
        color: Theme.of(context).colorScheme.outline,
      ),
    );
  }
}

ImageProvider productImageProvider(String path) {
  return path.startsWith('assets/') ? AssetImage(path) : FileImage(File(path));
}
