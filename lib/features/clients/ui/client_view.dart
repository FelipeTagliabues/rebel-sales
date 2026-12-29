import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import 'client_card.dart';

/// [ClientCard] a partir do registro do banco.
class ClientView extends StatelessWidget {
  const ClientView(
    this.client, {
    super.key,
    this.onTap,
    this.trailing,
    this.highlighted = false,
  });

  final Client client;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return ClientCard(
      businessName: client.businessName,
      ownerName: client.ownerName,
      city: client.city,
      protocol: client.protocol,
      status: client.status,
      onTap: onTap,
      trailing: trailing,
      highlighted: highlighted,
    );
  }
}
