import 'package:material_ui/material_ui.dart';

import '../../../core/ui/empty_state.dart';
import 'admin_page.dart';

class TeamScreen extends StatelessWidget {
  const TeamScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminPage(
      title: 'Equipe',
      body: EmptyState(icon: Icons.construction_outlined, title: 'Equipe'),
    );
  }
}
