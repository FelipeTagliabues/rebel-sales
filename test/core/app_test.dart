import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rebel_sales/core/app.dart';
import 'package:rebel_sales/core/database/app_database.dart';
import 'package:rebel_sales/core/database/database_provider.dart';

/// O app com o banco em memória no lugar do banco do aparelho.
Widget testApp() {
  return ProviderScope(
    overrides: [
      databaseProvider.overrideWith((ref) {
        final db = AppDatabase(
          DatabaseConnection(
            NativeDatabase.memory(),
            closeStreamsSynchronously: true,
          ),
        );
        ref.onDispose(db.close);
        return db;
      }),
    ],
    child: const RebelSalesApp(),
  );
}

void main() {
  for (final screen in ['Catálogo', 'Clientes']) {
    testWidgets('Início abre $screen e volta', (tester) async {
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text(screen));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, screen), findsOneWidget);

      // Mesmo caminho do botão "voltar" do Android.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Rebel Sales'), findsOneWidget);
    });
  }

  testWidgets('Catálogo mostra os produtos da carga', (tester) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Catálogo'));
    await tester.pumpAndSettle();

    expect(find.text('12 produtos'), findsOneWidget);
    expect(find.text('Água mineral 500 ml'), findsOneWidget);
  });
}
