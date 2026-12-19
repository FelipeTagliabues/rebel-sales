import 'package:material_ui/material_ui.dart';

import '../../../core/ui/empty_state.dart';
import 'admin_page.dart';

class AdminClientsScreen extends StatelessWidget {
  const AdminClientsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminPage(
      title: 'Clientes',
      body: EmptyState(icon: Icons.construction_outlined, title: 'Clientes'),
    );
  }
}
