import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_card.dart';
import '../../../core/ui/status_chip.dart';

/// Cliente: estabelecimento, titular, cidade e protocolo.
/// [highlighted] marca o cliente escolhido no pedido.
class ClientCard extends StatelessWidget {
  const ClientCard({
    super.key,
    required this.businessName,
    required this.ownerName,
    required this.city,
    required this.protocol,
    this.onTap,
    this.trailing,
    this.highlighted = false,
    this.status,
  });

  final String businessName;
  final String ownerName;
  final String city;
  final String protocol;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool highlighted;

  /// Situação na aprovação (`pending`, `rejected`); aprovado não mostra nada.
  final String? status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final colors = theme.colorScheme;
    final trailing = this.trailing;

    return AppCard(
      onTap: onTap,
      highlighted: highlighted,
      mergeSemantics: trailing == null,
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          ExcludeSemantics(
            child: CircleAvatar(
              backgroundColor: colors.primaryContainer,
              foregroundColor: colors.onPrimaryContainer,
              child: const Icon(Icons.storefront_outlined),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(businessName, style: text.titleMedium),
                Text(
                  ownerName,
                  style: text.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                Text(
                  '$city · $protocol',
                  style: text.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                if (clientStatusChip(status) case final chip?)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxs),
                    child: chip,
                  ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Chip da aprovação do cliente: pendente (neutro) ou recusado (erro).
/// Aprovado e mesclado não mostram nada.
StatusChip? clientStatusChip(String? status) => switch (status) {
  'pending' => const StatusChip(
    label: 'Aguardando aprovação',
    tone: StatusTone.neutral,
    icon: Icons.hourglass_empty,
  ),
  'rejected' => const StatusChip(
    label: 'Recusado pela administradora',
    tone: StatusTone.negative,
    icon: Icons.block,
  ),
  _ => null,
};
