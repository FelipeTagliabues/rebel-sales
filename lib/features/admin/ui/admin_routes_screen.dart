import 'package:material_ui/material_ui.dart';

import '../../../core/ui/empty_state.dart';
import 'admin_page.dart';

class AdminRoutesScreen extends StatelessWidget {
  const AdminRoutesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminPage(
      title: 'Rotas',
      body: EmptyState(icon: Icons.construction_outlined, title: 'Rotas'),
    );
  }
}
