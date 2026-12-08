import 'package:material_ui/material_ui.dart';

import '../../../core/ui/app_navigation_bar.dart';
import '../../../core/ui/bottom_action_bar.dart';
import 'catalog_list.dart';

class CatalogScreen extends StatelessWidget {
  const CatalogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Catálogo')),
      body: const CatalogList(),
      bottomNavigationBar: const BottomActionBar(
        navigation: AppNavigationBar(current: AppDestination.catalog),
      ),
    );
  }
}
