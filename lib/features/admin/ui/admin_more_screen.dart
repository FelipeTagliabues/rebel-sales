import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/routes.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_card.dart';
import 'admin_page.dart';

/// "Mais", no celular: o que não cabe na barra inferior.
class AdminMoreScreen extends StatelessWidget {
  const AdminMoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget item(IconData icon, String title, String subtitle, String route) =>
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: AppCard(
            onTap: () => context.go(route),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(icon),
              title: Text(title),
              subtitle: Text(subtitle),
              trailing: const Icon(Icons.chevron_right),
            ),
          ),
        );

    return AdminPage(
      title: 'Mais',
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          item(
            Icons.inventory_2_outlined,
            'Catálogo',
            'Produtos e categorias',
            Routes.adminCatalog,
          ),
          item(
            Icons.badge_outlined,
            'Equipe',
            'Vendedores, cadastro e metas',
            Routes.adminTeam,
          ),
          item(
            Icons.account_circle_outlined,
            'Meu perfil',
            'Foto de perfil',
            Routes.adminProfile,
          ),
        ],
      ),
    );
  }
}
