import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/core/database/app_database.dart';
import 'package:rebel_sales/features/clients/data/client_repository.dart';
import 'package:rebel_sales/features/clients/domain/client_input.dart';

void main() {
  test('fechar e reabrir o banco mantém cliente, outbox e contador', () async {
    final folder = Directory.systemTemp.createTempSync('rebel_sales_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File('${folder.path}/db.sqlite');
    const input = ClientInput(
      ownerName: 'Maria',
      businessName: 'Mercado',
      street: 'Rua A',
      number: '1',
      city: 'Campinas',
      phone: '1999',
    );

    var db = AppDatabase(NativeDatabase(file));
    await ClientRepository(db).create(input);
    await db.close();

    db = AppDatabase(NativeDatabase(file));
    addTearDown(() => db.close());
    expect(await db.select(db.clients).get(), hasLength(1));
    expect(await db.select(db.outbox).get(), hasLength(1));
    expect((await ClientRepository(db).create(input)).protocol, 'C-0002');
  });
}
