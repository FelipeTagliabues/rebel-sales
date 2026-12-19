import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rebel_sales/core/app.dart';
import 'package:rebel_sales/core/database/app_database.dart';
import 'package:rebel_sales/core/database/database_provider.dart';
import 'package:rebel_sales/features/auth/data/session_controller.dart';
import 'package:rebel_sales/features/auth/domain/auth_gateway.dart';

import 'fake_auth.dart';
import 'seed_catalog.dart';

AppDatabase memoryDatabase() => AppDatabase(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

/// Abre o app em tela de celular (360 × 760) com o banco em memória.
///
/// Por padrão o vendedor [seller] já está dentro; com [signedInAs] null o
/// app abre no login. [auth] é o servidor de autenticação falso.
Future<AppDatabase> pumpApp(
  WidgetTester tester, {
  List<Override> overrides = const [],
  FakeAccount? signedInAs = seller,
  AuthGateway? auth,
  bool withCatalog = true,
}) async {
  tester.view.physicalSize = const Size(1080, 2280);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  final db = memoryDatabase();
  addTearDown(db.close);
  if (signedInAs != null) await signInLocally(db, signedInAs);
  if (withCatalog) await seedCatalog(db);
  await _start(tester, db, [
    authGatewayProvider.overrideWithValue(auth ?? FakeAuthGateway()),
    ...overrides,
  ]);
  return db;
}

/// Fecha o app e abre de novo, com o mesmo banco.
Future<void> restartApp(
  WidgetTester tester,
  AppDatabase db, {
  AuthGateway? auth,
}) async {
  await tester.pumpWidget(const SizedBox());
  await _start(tester, db, [
    authGatewayProvider.overrideWithValue(auth ?? FakeAuthGateway()),
  ]);
}

Future<void> _start(
  WidgetTester tester,
  AppDatabase db, [
  List<Override> overrides = const [],
]) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), ...overrides],
      child: const RebelSalesApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Mesmo caminho do botão "voltar" do Android.
Future<void> systemBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

/// Tira avisos (SnackBar) da tela, sem depender do tempo que ficam à vista.
Future<void> dismissSnackBars(WidgetTester tester) async {
  for (final messenger in tester.stateList<ScaffoldMessengerState>(
    find.byType(ScaffoldMessenger),
  )) {
    messenger.removeCurrentSnackBar();
  }
  await tester.pumpAndSettle();
}
