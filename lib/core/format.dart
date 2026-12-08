/// `123456` centavos vira `R$ 1.234,56`. Só contas com inteiros.
String formatCents(int cents) => 'R\$ ${centsToText(cents)}';

/// Mesmo formato, sem o `R$`, para campos de edição.
String centsToText(int cents) {
  final sign = cents < 0 ? '-' : '';
  final value = cents.abs();
  final reais = '${value ~/ 100}'.replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (match) => '${match[1]}.',
  );
  return '$sign$reais,${'${value % 100}'.padLeft(2, '0')}';
}

/// Lê um preço digitado (`12`, `12,5`, `1.234,56` ou `12.50`) em centavos.
/// Devolve `null` se não for um preço.
int? parseCents(String text) {
  var value = text.replaceAll('R\$', '').replaceAll(' ', '');
  if (value.contains(',')) {
    value = value.replaceAll('.', '').replaceAll(',', '.');
  }
  final match = RegExp(r'^(\d{1,9})(?:\.(\d{0,2}))?$').firstMatch(value);
  if (match == null) return null;
  final cents = (match[2] ?? '').padRight(2, '0');
  return int.parse(match[1]!) * 100 + int.parse(cents);
}

/// Minúsculas e sem acentos, para a busca achar "Água" ao digitar "agua".
String normalizeForSearch(String text) {
  const accented = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const plain = 'aaaaaeeeeiiiiooooouuuuc';
  final result = StringBuffer();
  for (final char in text.trim().toLowerCase().split('')) {
    final index = accented.indexOf(char);
    result.write(index < 0 ? char : plain[index]);
  }
  return result.toString();
}

/// `07/12/2026`, na hora local.
String formatDate(DateTime date) {
  final local = date.toLocal();
  String two(int value) => '$value'.padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year}';
}

/// `07/12/2026 14:30`, na hora local.
String formatDateTime(DateTime date) {
  final local = date.toLocal();
  String two(int value) => '$value'.padLeft(2, '0');
  return '${formatDate(local)} ${two(local.hour)}:${two(local.minute)}';
}

/// Ordem alfabética que não joga os acentuados para o fim, como o SQLite faz.
int compareNames(String a, String b) =>
    normalizeForSearch(a).compareTo(normalizeForSearch(b));
