import 'package:material_ui/material_ui.dart';

import '../../../core/ui/status_chip.dart';
import '../domain/order_summary.dart';

String syncLabel(SyncState state) => switch (state) {
  SyncState.pending => 'Pendente de envio',
  SyncState.sending => 'Enviando',
  SyncState.error => 'Erro no envio',
  SyncState.conflict => 'Alterado pela administradora',
  SyncState.sent => 'Enviado',
};

/// Situação do envio como chip: verde só quando já está no servidor.
class SyncChip extends StatelessWidget {
  const SyncChip(this.state, {super.key});

  final SyncState state;

  @override
  Widget build(BuildContext context) {
    final (tone, icon) = switch (state) {
      SyncState.pending => (StatusTone.neutral, Icons.cloud_upload_outlined),
      SyncState.sending => (StatusTone.neutral, Icons.sync),
      SyncState.error => (StatusTone.negative, Icons.error_outline),
      SyncState.conflict => (StatusTone.negative, Icons.report_outlined),
      SyncState.sent => (StatusTone.positive, Icons.cloud_done_outlined),
    };
    return StatusChip(label: syncLabel(state), tone: tone, icon: icon);
  }
}

class CancelledChip extends StatelessWidget {
  const CancelledChip({super.key});

  @override
  Widget build(BuildContext context) {
    return const StatusChip(
      label: 'Cancelado',
      tone: StatusTone.negative,
      icon: Icons.block,
    );
  }
}

/// Chips do pedido: cancelado (se for) e envio.
List<Widget> orderStatusChips(OrderSummary summary) => [
  if (summary.isCancelled) const CancelledChip(),
  SyncChip(summary.syncState),
];
