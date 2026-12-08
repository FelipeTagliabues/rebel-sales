import 'package:material_ui/material_ui.dart';

import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';

/// Tom do status. Verde ([positive]) só para o que deu certo.
enum StatusTone { positive, neutral, negative, accent }

/// Situação com texto, para não depender só da cor.
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
  });

  final String label;
  final StatusTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final palette = AppPalette.of(context);
    final (background, foreground) = switch (tone) {
      StatusTone.positive => (
        palette.successContainer,
        palette.onSuccessContainer,
      ),
      StatusTone.neutral => (colors.surfaceContainerHighest, colors.onSurface),
      StatusTone.negative => (colors.errorContainer, colors.onErrorContainer),
      StatusTone.accent => (colors.primaryContainer, colors.onPrimaryContainer),
    };
    final icon = this.icon;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.small,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xxs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.xxs,
          children: [
            if (icon != null)
              Icon(icon, size: AppSizes.statusIcon, color: foreground),
            Flexible(
              child: Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
