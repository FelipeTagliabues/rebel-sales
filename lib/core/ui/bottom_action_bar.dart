import 'package:material_ui/material_ui.dart';

import '../theme/app_tokens.dart';
import 'app_navigation_bar.dart';

/// Rodapé fixo: ação principal (com resumo opcional à esquerda) e, se houver,
/// a navegação embaixo. Com fonte grande, o botão desce em vez de espremer.
class BottomActionBar extends StatelessWidget {
  const BottomActionBar({
    super.key,
    this.action,
    this.leading,
    this.navigation,
  });

  /// Normalmente um `PrimaryButton`. Sem [leading], ocupa a largura toda.
  final Widget? action;
  final Widget? leading;
  final AppNavigationBar? navigation;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final action = this.action;
    final leading = this.leading;
    final navigation = this.navigation;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (action != null)
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              border: Border(top: BorderSide(color: colors.outlineVariant)),
            ),
            child: SafeArea(
              top: false,
              // A navegação embaixo já cuida da borda do aparelho.
              bottom: navigation == null,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: leading == null
                    ? action
                    : SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: [leading, action],
                        ),
                      ),
              ),
            ),
          ),
        ?navigation,
      ],
    );
  }
}
