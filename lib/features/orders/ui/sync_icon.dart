import 'package:material_ui/material_ui.dart';

import '../domain/order_summary.dart';

String syncLabel(SyncState state) => switch (state) {
  SyncState.pending => 'Pendente de envio',
  SyncState.error => 'Erro no envio',
  SyncState.sent => 'Enviado',
};

class SyncIcon extends StatelessWidget {
  const SyncIcon(this.state, {super.key});

  final SyncState state;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (icon, color) = switch (state) {
      SyncState.pending => (Icons.cloud_upload_outlined, colors.outline),
      SyncState.error => (Icons.error_outline, colors.error),
      SyncState.sent => (Icons.cloud_done_outlined, colors.primary),
    };
    return Tooltip(
      message: syncLabel(state),
      child: Icon(icon, color: color, size: 20),
    );
  }
}
