import 'package:material_ui/material_ui.dart';

import '../theme/app_tokens.dart';

/// Base dos cartões: superfície, borda fina e raio do tema.
/// [highlighted] troca a borda pelo destaque (item ativo, rascunho).
/// O conteúdo é lido como um só item pelo leitor de tela.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.highlighted = false,
    this.mergeSemantics = true,
    this.padding = const EdgeInsets.all(AppSpacing.md),
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool highlighted;

  /// Lê o cartão como um item só. Desligue quando houver um botão próprio
  /// dentro dele, para o leitor de tela alcançar o botão.
  final bool mergeSemantics;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final content = Padding(padding: padding, child: child);
    return Card(
      shape: highlighted
          ? RoundedRectangleBorder(
              borderRadius: AppRadius.large,
              side: BorderSide(
                color: colors.primary,
                width: AppSizes.activeBorder,
              ),
            )
          : null,
      child: _merged(
        onTap == null ? content : InkWell(onTap: onTap, child: content),
      ),
    );
  }

  Widget _merged(Widget child) =>
      mergeSemantics ? MergeSemantics(child: child) : child;
}
