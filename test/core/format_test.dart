import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/core/format.dart';

void main() {
  test('formata centavos em reais', () {
    expect(formatCents(0), 'R\$ 0,00');
    expect(formatCents(5), 'R\$ 0,05');
    expect(formatCents(1234567), 'R\$ 12.345,67');
  });

  test('lê preços digitados sem usar ponto flutuante', () {
    expect(parseCents('12'), 1200);
    expect(parseCents('12,5'), 1250);
    expect(parseCents('12.50'), 1250);
    expect(parseCents('R\$ 1.234,56'), 123456);
    expect(parseCents('0,29'), 29);
  });

  test('recusa o que não é preço', () {
    for (final text in ['', 'abc', '-1', '1,234', '1,2,3']) {
      expect(parseCents(text), isNull, reason: text);
    }
  });
}
