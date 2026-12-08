import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_card.dart';

/// Pedido na lista: cliente, número e data, total e situação.
class OrderCard extends StatelessWidget {
  const OrderCard({
    super.key,
    required this.clientName,
    required this.number,
    required this.orderedAt,
    required this.totalCents,
    required this.statuses,
    this.cancelled = false,
    this.onTap,
  });

  final String clientName;

  /// Já formatado, como `#0001`.
  final String number;
  final DateTime orderedAt;
  final int totalCents;

  /// Chips de situação (envio, cancelado).
  final List<Widget> statuses;
  final bool cancelled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final colors = theme.colorScheme;

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(clientName, style: text.titleMedium),
          Text(
            '$number · ${formatDateTime(orderedAt)}',
            style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.xs),
          // Total e situação lado a lado; com fonte grande, quebram linha.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              Text(
                formatCents(totalCents),
                style: text.titleMedium?.copyWith(
                  color: cancelled
                      ? colors.onSurfaceVariant
                      : AppPalette.of(context).price,
                  decoration: cancelled ? TextDecoration.lineThrough : null,
                ),
              ),
              Wrap(
                spacing: AppSpacing.xxs,
                runSpacing: AppSpacing.xxs,
                children: statuses,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
