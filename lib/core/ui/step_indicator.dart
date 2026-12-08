import 'package:material_ui/material_ui.dart';

import '../theme/app_tokens.dart';

/// Passos de um fluxo; os já feitos e o atual ficam em destaque.
class StepIndicator extends StatelessWidget {
  const StepIndicator({super.key, required this.steps, required this.current});

  final List<String> steps;
  final int current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Semantics(
      label: 'Passo ${current + 1} de ${steps.length}: ${steps[current]}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          spacing: AppSpacing.xs,
          children: [
            for (final (index, step) in steps.indexed)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.xxs,
                  children: [
                    SizedBox(
                      height: AppSpacing.xxs,
                      width: double.infinity,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: index <= current
                              ? colors.primary
                              : colors.outlineVariant,
                          borderRadius: AppRadius.small,
                        ),
                      ),
                    ),
                    Text(
                      step,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: index == current
                            ? colors.primary
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
