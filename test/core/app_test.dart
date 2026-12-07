import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_app.dart';

void main() {
  for (final screen in ['Catálogo', 'Clientes']) {
    testWidgets('Início abre $screen e volta', (tester) async {
      await pumpApp(tester);

      await tapAndSettle(tester, find.text(screen));
      expect(find.widgetWithText(AppBar, screen), findsOneWidget);

      await systemBack(tester);
      expect(find.widgetWithText(AppBar, 'Rebel Sales'), findsOneWidget);
    });
  }
}
