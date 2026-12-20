import 'dart:async';

import 'package:drift/drift.dart' show Value;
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

const _input = ClientInput(
  ownerName: 'Maria',
  businessName: 'Mercado',
  street: 'Rua A',
  number: '10',
  city: 'Campinas',
  phone: '19999990000',
);

/// Espera a condição ficar verdadeira (tempo real, com limite).
Future<void> eventually(Future<bool> Function() condition) async {
  final end = DateTime.now().add(const Duration(seconds: 8));
  while (!await condition()) {
    if (DateTime.now().isAfter(end)) fail('a condição não chegou a valer');
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late FakeSyncServer server;
  late StreamController<void> network;
  late ProviderContainer container;

  setUp(() async {
    db = memoryDatabase();
    addTearDown(db.close);
    await signInLocally(db);
    server = FakeSyncServer();
    network = StreamController<void>.broadcast();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        syncGatewayProvider.overrideWithValue(server),
        connectivityHintProvider.overrideWithValue(network.stream),
      ],
    );
    addTearDown(network.close);
    addTearDown(container.dispose);
    await container.read(sessionProvider.future); // vendedor dentro
  });

  group('próxima nova tentativa', () {
    test('sem linha na fila não há nada agendado', () async {
      expect(await db.nextRetryAt(), isNull);
    });

    test('só conta linha que ainda pode ser reenviada', () async {
      final repo = ClientRepository(db);
      final a = await repo.create(_input);
      await repo.create(_input);
      final soon = DateTime.utc(2026, 12, 19, 12, 0, 15);
      await (db.update(db.outbox)..where((o) => o.recordId.equals(a.id))).write(
        OutboxCompanion(nextAttemptAt: Value(soon)),
      );
      // Erro permanente não é reenviado: não agenda nada.
      await (db.update(db.outbox)..where((o) => o.recordId.equals(a.id))).write(
        const OutboxCompanion(permanent: Value(true)),
      );
      expect(await db.nextRetryAt(), isNull);

      await (db.update(db.outbox)..where((o) => o.recordId.equals(a.id))).write(
        const OutboxCompanion(permanent: Value(false)),
      );
      expect(await db.nextRetryAt(), soon);
    });
  });

  test(
    'a rede voltando dispara o envio na hora, sem esperar a espera',
    () async {
      await ClientRepository(db).create(_input);
      // O primeiro envio cai: fica com espera de 15 s.
      server.failBefore.add(server.networkDown);
      container.read(syncRunnerProvider);

      await eventually(() async => server.calls.isNotEmpty);
      await eventually(() async => (await db.nextRetryAt()) != null);
      expect(await db.pendingCount(), 1);

      network.add(null); // o sistema avisa que há conexão

      await eventually(() async => await db.pendingCount() == 0);
      expect(server.clients, hasLength(1));
    },
  );

  test('o botão sincronizar agora ignora a espera e guarda a hora', () async {
    await ClientRepository(db).create(_input);
    server.failBefore.add(server.networkDown);
    final runner = container.read(syncRunnerProvider)!;
    await eventually(() async => (await db.nextRetryAt()) != null);
    expect(await db.readState(StateKeys.lastSyncAt), isNull);

    await runner.syncNow();

    expect(await db.pendingCount(), 0);
    expect(await db.readState(StateKeys.lastSyncAt), isNotNull);
    expect(container.read(syncActivityProvider), isFalse);
  });

  test('falha de requisição continua sendo offline, mesmo com rede', () async {
    await ClientRepository(db).create(_input);
    // O servidor não responde, ainda que o sistema diga que há conexão.
    server.onReceive = (_) async => throw server.networkDown;
    final runner = container.read(syncRunnerProvider)!;
    await eventually(() async => (await db.nextRetryAt()) != null);

    network.add(null); // "há conexão", mas o servidor não responde
    await eventually(() async => server.calls.length >= 2);
    await runner.cycle(force: true);

    expect(await db.pendingCount(), 1);
    expect(await db.readState(StateKeys.lastSyncAt), isNull);
  });

  group('envio automático desligado', () {
    test('a fila não sai sozinha; o botão envia', () async {
      await db.setAutoSend(false);
      await ClientRepository(db).create(_input);
      final runner = container.read(syncRunnerProvider)!;

      network.add(null); // nem a rede voltando dispara o envio
      await runner.cycle(force: true); // só baixa
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(server.calls, isEmpty);
      expect(await db.pendingCount(), 1);

      final report = await runner.sendPendingNow();
      expect(report?.sent, 1);
      expect(await db.pendingCount(), 0);
      expect(server.clients, hasLength(1));
      expect(container.read(syncActivityProvider), isFalse);
    });

    test('"Sincronizar agora" também envia', () async {
      await db.setAutoSend(false);
      await ClientRepository(db).create(_input);
      final runner = container.read(syncRunnerProvider)!;
      // Deixa o primeiro ciclo (só download) terminar.
      await eventually(() async => server.fetches.isNotEmpty);
      await eventually(() async => !container.read(syncActivityProvider));

      await runner.syncNow();
      await eventually(() async => await db.pendingCount() == 0);
      expect(server.clients, hasLength(1));
    });

    test('religar volta ao envio automático', () async {
      await db.setAutoSend(false);
      expect(await db.watchAutoSend().first, isFalse);
      await db.setAutoSend(true);
      expect(await db.watchAutoSend().first, isTrue);
      await ClientRepository(db).create(_input);
      container.read(syncRunnerProvider);
      await eventually(() async => await db.pendingCount() == 0);
    });
  });

  test('com a administradora dentro nada é enviado', () async {
    await db.endSession();
    await db.startAdminSession(
      userId: admin.id,
      name: admin.name,
      email: admin.email,
    );
    container.invalidate(sessionProvider);
    await container.read(sessionProvider.future);
    await ClientRepository(db).create(_input);
    final runner = container.read(syncRunnerProvider)!;

    expect(await runner.sendPendingNow(), isNull);
    await runner.syncNow();
    expect(server.calls, isEmpty);
    expect(server.fetches, isEmpty);
  });
}
