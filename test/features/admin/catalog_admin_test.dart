import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/features/admin/domain/admin_models.dart';
import 'package:rebel_sales/features/admin/domain/catalog_admin.dart';

import '../../support/admin_fixtures.dart';

void main() {
  final water = adminProduct('p1', 'Água');

  Map<String, String> problems({
    String id = 'new',
    String code = 'X1',
    String name = 'Suco',
    String? categoryId = 'cat-1',
    String units = '6',
    String price = '2,50',
  }) => productProblems(
    id: id,
    code: code,
    name: name,
    categoryId: categoryId,
    unitsPerPack: units,
    unitPrice: price,
    others: [water],
  );

  test('produto válido não tem problemas', () {
    expect(problems(), isEmpty);
  });

  test('campos obrigatórios, fardo inteiro e preço', () {
    final p = problems(
      code: ' ',
      name: '',
      categoryId: null,
      units: '0',
      price: 'abc',
    );
    expect(
      p.keys,
      unorderedEquals(['code', 'name', 'category', 'units', 'price']),
    );
  });

  test('código repetido em outro produto, ignorando maiúsculas', () {
    expect(problems(code: '0P1')['code'], contains('Já existe'));
    // O próprio produto pode manter o código.
    expect(problems(id: 'p1', code: '0p1'), isEmpty);
  });

  test('ordem das categorias e troca com a vizinha', () {
    const a = AdminCategory(id: 'a', name: 'Águas', sortOrder: 10);
    const b = AdminCategory(id: 'b', name: 'Bebidas', sortOrder: 20);
    final gone = AdminCategory(
      id: 'x',
      name: 'Velha',
      deletedAt: DateTime.utc(2026),
    );
    final ordered = orderedCategories([b, gone, a]);
    expect(ordered.map((c) => c.id), ['a', 'b']);

    final changes = moveCategory(ordered, 'b', -1);
    expect({for (final c in changes) c.id: c.sortOrder}, {'b': 10, 'a': 20});
    expect(moveCategory(ordered, 'a', -1), isEmpty);
  });

  test('busca por nome ou código, inativos só quando pedido', () {
    final off = AdminProduct(
      id: 'p9',
      code: 'Z9',
      categoryId: 'cat-1',
      name: 'Refri antigo',
      unitsPerPack: 6,
      unitPriceCents: 300,
      active: false,
    );
    expect(filterProducts([water, off]).map((p) => p.id), ['p1']);
    expect(
      filterProducts(
        [water, off],
        includeInactive: true,
        query: 'z9',
      ).single.id,
      'p9',
    );
    expect(activeProductsIn('cat-1', [water, off]), 1);
  });
}
