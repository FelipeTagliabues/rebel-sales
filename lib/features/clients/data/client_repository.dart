import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/database/device_state.dart';
import '../../../core/database/local_writes.dart';
import '../../../core/database/tables.dart' show utcNow;
import '../../../core/format.dart';
import '../domain/client_input.dart';

/// Toda gravação de cliente vai ao banco e à `outbox` na mesma transação.
class ClientRepository {
  ClientRepository(this._db);

  final AppDatabase _db;

  /// Clientes não excluídos nem mesclados, em ordem de estabelecimento.
  Stream<List<Client>> watchAll() {
    final query = _db.select(_db.clients)
      ..where((c) => c.deletedAt.isNull() & c.status.equals('merged').not());
    return query.watch().map(
      (clients) =>
          clients..sort((a, b) => compareNames(a.businessName, b.businessName)),
    );
  }

  Future<Client?> find(String id) {
    final query = _db.select(_db.clients)..where((c) => c.id.equals(id));
    return query.getSingleOrNull();
  }

  Future<Client> create(ClientInput input) {
    _check(input);
    return _db.transaction(() async {
      final number = await _db.nextCounter(CounterNames.clientProtocol);
      final client = await _db
          .into(_db.clients)
          .insertReturning(
            _companion(input).copyWith(
              protocol: Value(formatProtocol(number)),
              // Aguarda a administradora; a venda segue normalmente.
              status: const Value('pending'),
              sellerId: Value(await _db.readState(StateKeys.ownerId)),
            ),
          );
      await _db.enqueue('clients', client.id, client);
      return client;
    });
  }

  Future<Client> update(String id, ClientInput input) {
    _check(input);
    return _db.transaction(() async {
      final rows =
          await (_db.update(
            _db.clients,
          )..where((c) => c.id.equals(id))).writeReturning(
            _companion(input).copyWith(updatedAt: Value(utcNow())),
          );
      final client = rows.single;
      await _db.enqueue('clients', client.id, client);
      return client;
    });
  }

  void _check(ClientInput input) {
    if (!input.isComplete) {
      throw ArgumentError('Faltam campos obrigatórios do cliente.');
    }
  }

  ClientsCompanion _companion(ClientInput input) {
    String? optional(String value) =>
        value.trim().isEmpty ? null : value.trim();

    return ClientsCompanion(
      ownerName: Value(input.ownerName.trim()),
      businessName: Value(input.businessName.trim()),
      street: Value(input.street.trim()),
      number: Value(input.number.trim()),
      neighborhood: Value(optional(input.neighborhood)),
      city: Value(input.city.trim()),
      state: Value(optional(input.state)?.toUpperCase()),
      phone: Value(input.phone.trim()),
      notes: Value(optional(input.notes)),
    );
  }
}

final clientRepositoryProvider = Provider<ClientRepository>(
  (ref) => ClientRepository(ref.watch(databaseProvider)),
);

final clientsProvider = StreamProvider<List<Client>>(
  (ref) => ref.watch(clientRepositoryProvider).watchAll(),
);
