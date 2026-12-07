import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';

class ClientTile extends StatelessWidget {
  const ClientTile(this.client, {super.key, this.onTap, this.trailing});

  final Client client;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(client.businessName),
      subtitle: Text(
        '${client.ownerName}\n${client.city} · ${client.protocol}',
      ),
      isThreeLine: true,
      onTap: onTap,
      trailing: trailing,
    );
  }
}
