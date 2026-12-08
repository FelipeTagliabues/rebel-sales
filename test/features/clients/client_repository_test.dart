import 'dart:convert';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/core/database/app_database.dart';
import 'package:rebel_sales/features/clients/data/client_repository.dart';
import 'package:rebel_sales/features/clients/domain/client_input.dart';

import '../../support/test_app.dart';

ClientInput input({String business = 'Mercado Central', String state = ''}) =>
    ClientInput(
      ownerName: ' Maria da Silva ',
      businessName: business,
      street: 'Rua A',
      number: '10',
      city: 'Campinas',
      phone: '19 99999-0000',
      state: state,
    );

void main() {
  late AppDatabase db;
  late ClientRepository repository;

  setUp(() {
    db = memoryDatabase();
    repository = ClientRepository(db);
  });
  tearDown(() => db.close());

  test('protocolo é sequencial no formato C-0001', () async {
    final first = await repository.create(input());
    final second = await repository.create(input(business: 'Padaria'));

    expect(first.protocol, 'C-0001');
    expect(second.protocol, 'C-0002');
    expect(formatProtocol(12345), 'C-12345');
  });

  test('limpa espaços e deixa opcionais vazios como nulos', () async {
    final client = await repository.create(input(state: 'sp'));

    expect(client.ownerName, 'Maria da Silva');
    expect(client.neighborhood, isNull);
    expect(client.notes, isNull);
    expect(client.state, 'SP');
    expect(client.sellerId, isNull);
  });

  test('cria a linha da outbox com os nomes de coluna', () async {
    final client = await repository.create(input());

    final entry = await db.select(db.outbox).getSingle();
    expect(entry.entity, 'clients');
    expect(entry.recordId, client.id);

    final payload = jsonDecode(entry.payload) as Map<String, dynamic>;
    expect(payload['business_name'], 'Mercado Central');
    expect(payload['protocol'], 'C-0001');
    expect(payload.containsKey('seller_id'), isTrue);
    expect(payload['created_at'], endsWith('Z'));
  });

  test('editar atualiza a mesma linha da outbox, sem mudar a ordem', () async {
    final first = await repository.create(input());
    await repository.create(input(business: 'Padaria'));

    final edited = await repository.update(first.id, input(business: 'Novo'));

    expect(edited.protocol, 'C-0001');
    expect(edited.createdAt, first.createdAt);
    expect(edited.updatedAt.isBefore(first.updatedAt), isFalse);
    final entries = await (db.select(
      db.outbox,
    )..orderBy([(o) => OrderingTerm.asc(o.id)])).get();
    expect(entries, hasLength(2));
    expect(entries.first.recordId, first.id);
    expect(entries.first.payload, contains('"business_name":"Novo"'));
  });

  test('sem campo obrigatório não grava nem gasta protocolo', () async {
    expect(() => repository.create(input(business: '  ')), throwsArgumentError);

    expect((await repository.create(input())).protocol, 'C-0001');
  });

  test('se a outbox falhar, o cliente e o contador são desfeitos', () async {
    await db.customStatement('DROP TABLE outbox');

    await expectLater(repository.create(input()), throwsA(anything));

    expect(await db.select(db.clients).get(), isEmpty);
    expect(await db.select(db.counters).get(), isEmpty);
  });

  test('lista em ordem alfabética, mesmo com acento', () async {
    for (final name in ['Zeca', 'Ótica', 'bar do João']) {
      await repository.create(input(business: name));
    }

    final names = (await repository.watchAll().first).map(
      (c) => c.businessName,
    );

    expect(names, ['bar do João', 'Ótica', 'Zeca']);
  });

  test('busca ignora acentos e acha por protocolo', () async {
    await repository.create(input(business: 'Açougue São José'));
    await repository.create(input(business: 'Padaria'));
    final all = await db.select(db.clients).get();

    expect(filterClients(all, 'acougue sao'), hasLength(1));
    expect(filterClients(all, 'C-0002').single.businessName, 'Padaria');
    expect(filterClients(all, 'campinas'), hasLength(2));
  });
}
