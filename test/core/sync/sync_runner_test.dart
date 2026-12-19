import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/core/database/app_database.dart';
import 'package:rebel_sales/core/database/database_provider.dart';
import 'package:rebel_sales/core/database/device_state.dart';
import 'package:rebel_sales/core/sync/sync_runner.dart';
import 'package:rebel_sales/features/auth/data/session_controller.dart';
import 'package:rebel_sales/features/clients/data/client_repository.dart';
import 'package:rebel_sales/features/clients/domain/client_input.dart';

import '../../support/fake_auth.dart';
import '../../support/fake_sync_server.dart';
import '../../support/test_app.dart';

final _runnerProvider = Provider(SyncRunner.new);

void main() {
  late AppDatabase db;
  late FakeSyncServer server;
  late ProviderContainer container;

  setUp(() async {
    db = memoryDatabase();
    await signInLocally(db);
    server = FakeSyncServer();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        syncGatewayProvider.overrideWithValue(server),
      ],
    );
    addTearDown(container.dispose);
    await container.read(sessionProvider.future); // vendedor dentro
    addTearDown(db.close);
  });

  test('o tique periódico não faz nada com a outbox vazia', () async {
    final ran = await container.read(_runnerProvider).tick();

    expect(ran, isFalse);
    expect(server.calls, isEmpty);
  });

  test('o tique periódico envia quando há linha na outbox', () async {
    await ClientRepository(db).create(
      const ClientInput(
        ownerName: 'Maria',
        businessName: 'Mercado',
        street: 'Rua A',
        number: '10',
        city: 'Campinas',
        phone: '19999990000',
      ),
    );

    final ran = await container.read(_runnerProvider).tick();

    expect(ran, isTrue);
    expect(server.clients, hasLength(1));
    expect(await db.pendingCount(), 0);
  });
}
