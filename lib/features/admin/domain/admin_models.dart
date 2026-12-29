// Registros do servidor como a área da administradora os vê. Lidos e
// gravados com os nomes das colunas do servidor (`seller_id`).

DateTime? _date(Object? value) =>
    value == null ? null : DateTime.parse(value as String).toUtc();

int _int(Object? value) => (value as num).toInt();
int? _intOrNull(Object? value) => value == null ? null : (value as num).toInt();
String? _blankToNull(String? value) =>
    value == null || value.trim().isEmpty ? null : value.trim();

/// Perfil (vendedor ou administradora).
class TeamMember {
  const TeamMember({
    required this.id,
    required this.name,
    required this.role,
    this.active = true,
    this.email,
    this.avatarPath,
    this.updatedAt,
  });

  factory TeamMember.fromRow(Map<String, Object?> row) => TeamMember(
    id: row['id']! as String,
    name: row['name']! as String,
    role: row['role']! as String,
    active: row['active'] as bool? ?? true,
    email: row['email'] as String?,
    avatarPath: row['avatar_path'] as String?,
    updatedAt: _date(row['updated_at']),
  );

  final String id;
  final String name;
  final String role;
  final bool active;
  final String? email;
  final String? avatarPath;
  final DateTime? updatedAt;

  bool get isSeller => role == 'seller';
}

enum ClientStatus {
  pending('Aguardando aprovação'),
  approved('Aprovado'),
  rejected('Recusado'),
  merged('Mesclado');

  const ClientStatus(this.label);

  final String label;

  static ClientStatus parse(Object? value) => ClientStatus.values.firstWhere(
    (s) => s.name == value,
    orElse: () => ClientStatus.approved,
  );
}

class AdminClient {
  const AdminClient({
    required this.id,
    required this.protocol,
    required this.sellerId,
    required this.ownerName,
    required this.businessName,
    required this.street,
    required this.number,
    required this.city,
    required this.phone,
    this.neighborhood,
    this.state,
    this.notes,
    this.status = ClientStatus.approved,
    this.mergedInto,
    this.createdAt,
    this.deletedAt,
  });

  factory AdminClient.fromRow(Map<String, Object?> row) => AdminClient(
    id: row['id']! as String,
    protocol: row['protocol']! as String,
    sellerId: row['seller_id']! as String,
    ownerName: row['owner_name']! as String,
    businessName: row['business_name']! as String,
    street: row['street']! as String,
    number: row['number']! as String,
    city: row['city']! as String,
    phone: row['phone']! as String,
    neighborhood: row['neighborhood'] as String?,
    state: row['state'] as String?,
    notes: row['notes'] as String?,
    status: ClientStatus.parse(row['status']),
    mergedInto: row['merged_into'] as String?,
    createdAt: _date(row['created_at']),
    deletedAt: _date(row['deleted_at']),
  );

  final String id;

  /// Vazio num cliente novo da administradora: o servidor gera `A-0001`.
  final String protocol;
  final String sellerId;
  final String ownerName;
  final String businessName;
  final String street;
  final String number;
  final String city;
  final String phone;
  final String? neighborhood;
  final String? state;
  final String? notes;
  final ClientStatus status;
  final String? mergedInto;
  final DateTime? createdAt;
  final DateTime? deletedAt;

  /// Colunas que a administradora grava (status e revisão vão por funções
  /// próprias; o protocolo vazio é preenchido pelo servidor).
  Map<String, Object?> toRow() => {
    'id': id,
    'protocol': protocol,
    'seller_id': sellerId,
    'owner_name': ownerName.trim(),
    'business_name': businessName.trim(),
    'street': street.trim(),
    'number': number.trim(),
    'city': city.trim(),
    'phone': phone.trim(),
    'neighborhood': _blankToNull(neighborhood),
    'state': _blankToNull(state)?.toUpperCase(),
    'notes': _blankToNull(notes),
    'updated_at': DateTime.now().toUtc().toIso8601String(),
  };
}

class AdminOrder {
  const AdminOrder({
    required this.id,
    required this.sellerId,
    required this.clientId,
    required this.number,
    required this.status,
    required this.totalCents,
    required this.orderedAt,
    this.paymentMethod,
    this.notes,
    this.revision = 0,
    this.lastEditedBy,
  });

  factory AdminOrder.fromRow(Map<String, Object?> row) => AdminOrder(
    id: row['id']! as String,
    sellerId: row['seller_id']! as String,
    clientId: row['client_id']! as String,
    number: _int(row['number']),
    status: row['status']! as String,
    totalCents: _int(row['total_cents']),
    orderedAt: _date(row['ordered_at'])!,
    paymentMethod: row['payment_method'] as String?,
    notes: row['notes'] as String?,
    revision: _intOrNull(row['revision']) ?? 0,
    lastEditedBy: row['last_edited_by'] as String?,
  );

  final String id;
  final String sellerId;
  final String clientId;
  final int number;

  /// `confirmed` ou `cancelled`.
  final String status;
  final int totalCents;
  final DateTime orderedAt;
  final String? paymentMethod;
  final String? notes;
  final int revision;
  final String? lastEditedBy;

  bool get isCancelled => status == 'cancelled';

  AdminOrder copyWith({
    String? clientId,
    String? status,
    int? totalCents,
    String? paymentMethod,
    String? notes,
  }) => AdminOrder(
    id: id,
    sellerId: sellerId,
    clientId: clientId ?? this.clientId,
    number: number,
    status: status ?? this.status,
    totalCents: totalCents ?? this.totalCents,
    orderedAt: orderedAt,
    paymentMethod: paymentMethod ?? this.paymentMethod,
    notes: notes ?? this.notes,
    revision: revision,
    lastEditedBy: lastEditedBy,
  );

  Map<String, Object?> toEditRow() => {
    'id': id,
    'client_id': clientId,
    'status': status,
    'payment_method': _blankToNull(paymentMethod),
    'notes': _blankToNull(notes),
    'total_cents': totalCents,
  };
}

class AdminOrderItem {
  const AdminOrderItem({
    required this.id,
    required this.orderId,
    required this.productId,
    required this.productCode,
    required this.productName,
    required this.saleUnit,
    required this.quantity,
    required this.unitsPerPack,
    required this.listPriceCents,
    required this.priceCents,
    this.deletedAt,
  });

  factory AdminOrderItem.fromRow(Map<String, Object?> row) => AdminOrderItem(
    id: row['id']! as String,
    orderId: row['order_id']! as String,
    productId: row['product_id']! as String,
    productCode: row['product_code']! as String,
    productName: row['product_name']! as String,
    saleUnit: row['sale_unit']! as String,
    quantity: _int(row['quantity']),
    unitsPerPack: _int(row['units_per_pack']),
    listPriceCents: _int(row['list_price_cents']),
    priceCents: _int(row['price_cents']),
    deletedAt: _date(row['deleted_at']),
  );

  final String id;
  final String orderId;
  final String productId;
  final String productCode;
  final String productName;

  /// `pack` ou `unit`.
  final String saleUnit;
  final int quantity;
  final int unitsPerPack;
  final int listPriceCents;
  final int priceCents;
  final DateTime? deletedAt;

  int get totalCents => quantity * priceCents;
  bool get isPack => saleUnit == 'pack';

  AdminOrderItem copyWith({
    int? quantity,
    int? priceCents,
    DateTime? deletedAt,
  }) => AdminOrderItem(
    id: id,
    orderId: orderId,
    productId: productId,
    productCode: productCode,
    productName: productName,
    saleUnit: saleUnit,
    quantity: quantity ?? this.quantity,
    unitsPerPack: unitsPerPack,
    listPriceCents: listPriceCents,
    priceCents: priceCents ?? this.priceCents,
    deletedAt: deletedAt ?? this.deletedAt,
  );

  Map<String, Object?> toRow() => {
    'id': id,
    'order_id': orderId,
    'product_id': productId,
    'product_code': productCode,
    'product_name': productName,
    'sale_unit': saleUnit,
    'quantity': quantity,
    'units_per_pack': unitsPerPack,
    'list_price_cents': listPriceCents,
    'price_cents': priceCents,
    'deleted_at': deletedAt?.toIso8601String(),
  };
}

class AdminCategory {
  const AdminCategory({
    required this.id,
    required this.name,
    this.sortOrder = 0,
    this.deletedAt,
  });

  factory AdminCategory.fromRow(Map<String, Object?> row) => AdminCategory(
    id: row['id']! as String,
    name: row['name']! as String,
    sortOrder: _intOrNull(row['sort_order']) ?? 0,
    deletedAt: _date(row['deleted_at']),
  );

  final String id;
  final String name;
  final int sortOrder;
  final DateTime? deletedAt;

  Map<String, Object?> toRow() => {
    'id': id,
    'name': name.trim(),
    'sort_order': sortOrder,
    'deleted_at': deletedAt?.toIso8601String(),
    'updated_at': DateTime.now().toUtc().toIso8601String(),
  };
}

class AdminProduct {
  const AdminProduct({
    required this.id,
    required this.code,
    required this.categoryId,
    required this.name,
    required this.unitsPerPack,
    required this.unitPriceCents,
    this.description = '',
    this.imagePath,
    this.active = true,
  });

  factory AdminProduct.fromRow(Map<String, Object?> row) => AdminProduct(
    id: row['id']! as String,
    code: row['code']! as String,
    categoryId: row['category_id']! as String,
    name: row['name']! as String,
    unitsPerPack: _int(row['units_per_pack']),
    unitPriceCents: _int(row['unit_price_cents']),
    description: row['description'] as String? ?? '',
    imagePath: row['image_path'] as String?,
    active: row['active'] as bool? ?? true,
  );

  final String id;
  final String code;
  final String categoryId;
  final String name;
  final int unitsPerPack;
  final int unitPriceCents;
  final String description;
  final String? imagePath;
  final bool active;

  int get packPriceCents => unitsPerPack * unitPriceCents;

  Map<String, Object?> toRow() => {
    'id': id,
    'code': code.trim(),
    'category_id': categoryId,
    'name': name.trim(),
    'units_per_pack': unitsPerPack,
    'unit_price_cents': unitPriceCents,
    'description': description.trim(),
    'image_path': imagePath,
    'active': active,
    'updated_at': DateTime.now().toUtc().toIso8601String(),
  };
}

class SellerGoal {
  const SellerGoal({
    required this.id,
    required this.sellerId,
    this.dailyClients,
    this.weeklyClients,
    this.dailySalesCents,
    this.weeklySalesCents,
  });

  factory SellerGoal.fromRow(Map<String, Object?> row) => SellerGoal(
    id: row['id']! as String,
    sellerId: row['seller_id']! as String,
    dailyClients: _intOrNull(row['daily_clients']),
    weeklyClients: _intOrNull(row['weekly_clients']),
    dailySalesCents: _intOrNull(row['daily_sales_cents']),
    weeklySalesCents: _intOrNull(row['weekly_sales_cents']),
  );

  final String id;
  final String sellerId;
  final int? dailyClients;
  final int? weeklyClients;
  final int? dailySalesCents;
  final int? weeklySalesCents;

  Map<String, Object?> toRow() => {
    'id': id,
    'seller_id': sellerId,
    'daily_clients': dailyClients,
    'weekly_clients': weeklyClients,
    'daily_sales_cents': dailySalesCents,
    'weekly_sales_cents': weeklySalesCents,
    'updated_at': DateTime.now().toUtc().toIso8601String(),
  };
}
