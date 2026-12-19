import 'package:material_ui/material_ui.dart';

import '../../../core/ui/empty_state.dart';
import 'admin_page.dart';

class AdminCatalogScreen extends StatelessWidget {
  const AdminCatalogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminPage(
      title: 'Catálogo',
      body: EmptyState(icon: Icons.construction_outlined, title: 'Catálogo'),
    );
  }
}
