import 'package:material_ui/material_ui.dart';

import '../../../core/ui/empty_state.dart';
import 'admin_page.dart';

class AdminOrdersScreen extends StatelessWidget {
  const AdminOrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminPage(
      title: 'Pedidos',
      body: EmptyState(icon: Icons.construction_outlined, title: 'Pedidos'),
    );
  }
}
