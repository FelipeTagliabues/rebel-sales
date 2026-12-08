import 'package:material_ui/material_ui.dart';

import '../theme/app_tokens.dart';

/// Limita a largura do conteúdo e centraliza em telas largas
/// (tablet, celular deitado). Em celular em pé, não muda nada.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.maxContentWidth),
        child: child,
      ),
    );
  }
}

/// Dois campos lado a lado quando cabem; um embaixo do outro em tela
/// estreita ou com fonte ampliada. [flex] divide a largura.
class FieldPair extends StatelessWidget {
  const FieldPair({
    super.key,
    required this.first,
    required this.second,
    this.flex = (2, 1),
  });

  final Widget first;
  final Widget second;
  final (int, int) flex;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaledWidth = MediaQuery.textScalerOf(context)
            .scale(AppSizes.twoFieldsMinWidth);
        if (constraints.maxWidth < scaledWidth) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.sm,
            children: [first, second],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.sm,
          children: [
            Expanded(flex: flex.$1, child: first),
            Expanded(flex: flex.$2, child: second),
          ],
        );
      },
    );
  }
}
