import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/features/admin/domain/admin_models.dart';
import 'package:rebel_sales/features/admin/domain/client_review.dart';

import '../../support/admin_fixtures.dart';

void main() {
  final pending = adminClient(
    'n',
    'Mercado São João',
    status: ClientStatus.pending,
    phone: '(14) 99999-0000',
  );
  final same = adminClient('a', 'Mercado Sao Joao Ltda');
  final other = adminClient('b', 'Padaria Sol');
  final otherSeller = adminClient(
    'c',
    'Mercado São João',
    sellerId: 'seller-2',
  );
  final merged = adminClient(
    'd',
    'Mercado São João',
    status: ClientStatus.merged,
  );
  final all = [pending, same, other, otherSeller, merged];

  test('duplicados: mesmo vendedor, nome parecido sem acento', () {
    expect(possibleDuplicates(pending, all).map((c) => c.id), ['a']);
  });

  test('duplicados: mesmo telefone também conta', () {
    final phoneTwin = AdminClient(
      id: 'p',
      protocol: 'C-9',
      sellerId: 'seller-1',
      ownerName: 'X',
      businessName: 'Outro nome',
      street: 'R',
      number: '1',
      city: 'Bauru',
      phone: '(14) 99999-0000',
    );
    expect(
      possibleDuplicates(pending, [...all, phoneTwin]).map((c) => c.id),
      unorderedEquals(['a', 'p']),
    );
  });

  test('abas e busca', () {
    expect(filterClients(all, tab: ClientTab.pending).map((c) => c.id), ['n']);
    expect(
      filterClients(all, tab: ClientTab.all).map((c) => c.id),
      isNot(contains('d')),
    );
    expect(
      filterClients(all, tab: ClientTab.all, sellerId: 'seller-2').single.id,
      'c',
    );
    expect(
      filterClients(all, tab: ClientTab.all, query: 'padaria').single.id,
      'b',
    );
  });

  test('mesclar só em cliente do mesmo vendedor, ativo', () {
    final rejected = adminClient('r', 'R', status: ClientStatus.rejected);
    expect(
      mergeTargets(pending, [...all, rejected]).map((c) => c.id),
      unorderedEquals(['a', 'b']),
    );
  });
}
