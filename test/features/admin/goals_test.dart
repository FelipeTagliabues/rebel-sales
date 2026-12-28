import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/core/ui/person_avatar.dart';
import 'package:rebel_sales/features/admin/domain/admin_models.dart';
import 'package:rebel_sales/features/admin/domain/goals.dart';

void main() {
  test('iniciais sem "da", "de"; nome vazio vira ?', () {
    expect(initialsOf('Maria da Silva'), 'MS');
    expect(initialsOf('  ana  '), 'A');
    expect(initialsOf('João Pedro de Souza'), 'JS');
    expect(initialsOf(''), '?');
  });

  test('metas: vazio é sem meta; dinheiro em centavos', () {
    final r = goalFromForm(
      sellerId: 's1',
      dailyClients: '8',
      weeklyClients: '',
      dailySales: '1.500,50',
      weeklySales: ' ',
    );
    expect(r.problems, isEmpty);
    expect(r.goal!.dailyClients, 8);
    expect(r.goal!.weeklyClients, isNull);
    expect(r.goal!.dailySalesCents, 150050);
    expect(r.goal!.weeklySalesCents, isNull);
  });

  test('metas: mantém o id da meta atual e recusa valores inválidos', () {
    const current = SellerGoal(id: 'g1', sellerId: 's1', dailyClients: 5);
    final ok = goalFromForm(
      sellerId: 's1',
      current: current,
      dailyClients: '6',
      weeklyClients: '30',
      dailySales: '',
      weeklySales: '',
    );
    expect(ok.goal!.id, 'g1');

    final bad = goalFromForm(
      sellerId: 's1',
      dailyClients: '-1',
      weeklyClients: 'x',
      dailySales: 'abc',
      weeklySales: '',
    );
    expect(bad.goal, isNull);
    expect(
      bad.problems.keys,
      unorderedEquals(['dailyClients', 'weeklyClients', 'dailySales']),
    );
  });
}
