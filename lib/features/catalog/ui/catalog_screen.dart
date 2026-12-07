import 'package:material_ui/material_ui.dart';

import 'catalog_list.dart';

class CatalogScreen extends StatelessWidget {
  const CatalogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Catálogo')),
      body: const CatalogList(),
    );
  }
}
