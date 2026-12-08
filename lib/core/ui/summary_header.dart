import 'package:material_ui/material_ui.dart';

import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import 'app_card.dart';

class SummaryMetric {
  const SummaryMetric(this.label, this.value);

  final String label;
  final String value;
}

/// Resumo no topo da tela: rótulo, valor grande em destaque e métricas.
class SummaryHeader extends StatelessWidget {
  const SummaryHeader({
    super.key,
    required this.title,
    required this.value,
    this.caption,
    this.trailing,
    this.metrics = const [],
  });

  final String title;
  final String value;
  final String? caption;
  final Widget? trailing;
  final List<SummaryMetric> metrics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final muted = theme.colorScheme.onSurfaceVariant;
    final caption = this.caption;
    final trailing = this.trailing;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              Text(title, style: text.titleSmall?.copyWith(color: muted)),
              ?trailing,
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            value,
            style: text.headlineMedium?.copyWith(
              color: AppPalette.of(context).price,
            ),
          ),
          if (caption != null)
            Text(caption, style: text.bodyMedium?.copyWith(color: muted)),
          if (metrics.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Divider(),
            ),
            Wrap(
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.sm,
              children: [
                for (final metric in metrics)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        metric.label,
                        style: text.bodySmall?.copyWith(color: muted),
                      ),
                      Text(metric.value, style: text.titleMedium),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
