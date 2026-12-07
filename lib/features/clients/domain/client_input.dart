import '../../../core/database/app_database.dart';
import '../../../core/format.dart';

/// Dados que a pessoa preenche. Protocolo e datas são gerados pelo app.
class ClientInput {
  const ClientInput({
    required this.ownerName,
    required this.businessName,
    required this.street,
    required this.number,
    required this.city,
    required this.phone,
    this.neighborhood = '',
    this.state = '',
    this.notes = '',
  });

  final String ownerName;
  final String businessName;
  final String street;
  final String number;
  final String city;
  final String phone;
  final String neighborhood;
  final String state;
  final String notes;

  bool get isComplete => [
    ownerName,
    businessName,
    street,
    number,
    city,
    phone,
  ].every((value) => value.trim().isNotEmpty);
}

String formatProtocol(int number) => 'C-${'$number'.padLeft(4, '0')}';

/// Busca por estabelecimento, titular, cidade, telefone ou protocolo.
List<Client> filterClients(List<Client> clients, String query) {
  final term = normalizeForSearch(query);
  if (term.isEmpty) return clients;
  return clients
      .where(
        (client) => [
          client.businessName,
          client.ownerName,
          client.city,
          client.phone,
          client.protocol,
        ].any((value) => normalizeForSearch(value).contains(term)),
      )
      .toList();
}
