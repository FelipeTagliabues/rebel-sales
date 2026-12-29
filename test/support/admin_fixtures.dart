import 'package:rebel_sales/features/admin/domain/admin_models.dart';

import 'fake_admin_gateway.dart';

AdminClient adminClient(
  String id,
  String name, {
  String sellerId = 'seller-1',
  ClientStatus status = ClientStatus.approved,
  String city = 'Bauru',
  String? phone,
}) => AdminClient(
  id: id,
  protocol: 'C-${id.hashCode.abs() % 9000 + 1000}',
  sellerId: sellerId,
  ownerName: 'Titular de $name',
  businessName: name,
  street: 'Rua A',
  number: '1',
  city: city,
  phone:
      phone ??
      '14 9${'${id.codeUnits.fold(7, (a, b) => a * 31 + b) % 100000000}'.padLeft(8, '0')}',
  status: status,
);

AdminProduct adminProduct(String id, String name, {int unitCents = 150}) =>
    AdminProduct(
      id: id,
      code: '0$id',
      categoryId: 'cat-1',
      name: name,
      unitsPerPack: 12,
      unitPriceCents: unitCents,
    );

/// Dois vendedores, três clientes, dois produtos e dois pedidos de hoje.
extension AdminFixtures on FakeAdminGateway {
  void seedSample({DateTime? now}) {
    final today = (now ?? DateTime.now()).toUtc();
    members.addAll(const [
      TeamMember(id: 'admin-1', name: 'Administradora', role: 'admin'),
      TeamMember(id: 'seller-1', name: 'Vendedor Um', role: 'seller'),
      TeamMember(id: 'seller-2', name: 'Vendedora Dois', role: 'seller'),
    ]);
    clientRows.addAll([
      adminClient('c1', 'Mercado Azul'),
      adminClient('c2', 'Padaria Sol', status: ClientStatus.rejected),
      adminClient('c3', 'Bar do Zé', sellerId: 'seller-2'),
    ]);
    categoryRows.add(const AdminCategory(id: 'cat-1', name: 'Bebidas'));
    productRows.addAll([
      adminProduct('p1', 'Água 500 ml'),
      adminProduct('p2', 'Suco 1 L', unitCents: 600),
    ]);
    orderRows.addAll([
      AdminOrder(
        id: 'o1',
        sellerId: 'seller-1',
        clientId: 'c2',
        number: 1,
        status: 'confirmed',
        totalCents: 2 * 1800,
        orderedAt: today,
      ),
      AdminOrder(
        id: 'o2',
        sellerId: 'seller-2',
        clientId: 'c3',
        number: 1,
        status: 'confirmed',
        totalCents: 600,
        orderedAt: today.subtract(const Duration(minutes: 5)),
      ),
    ]);
    itemRows.addAll(const [
      AdminOrderItem(
        id: 'i1',
        orderId: 'o1',
        productId: 'p1',
        productCode: '0p1',
        productName: 'Água 500 ml',
        saleUnit: 'pack',
        quantity: 2,
        unitsPerPack: 12,
        listPriceCents: 1800,
        priceCents: 1800,
      ),
      AdminOrderItem(
        id: 'i2',
        orderId: 'o2',
        productId: 'p2',
        productCode: '0p2',
        productName: 'Suco 1 L',
        saleUnit: 'unit',
        quantity: 1,
        unitsPerPack: 12,
        listPriceCents: 600,
        priceCents: 600,
      ),
    ]);
  }
}
