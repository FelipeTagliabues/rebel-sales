import 'package:material_ui/material_ui.dart';

import '../../../core/ui/empty_state.dart';
import 'admin_page.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminPage(
      title: 'Painel',
      body: EmptyState(icon: Icons.construction_outlined, title: 'Painel'),
    );
  }
}
