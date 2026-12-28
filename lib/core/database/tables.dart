import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

DateTime utcNow() => DateTime.now().toUtc();

/// Colunas de toda tabela de negócio. Linha não é apagada: recebe `deletedAt`.
mixin BusinessColumns on Table {
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();
  DateTimeColumn get createdAt => dateTime().clientDefault(utcNow)();

  /// Preenchido na criação; quem altera a linha precisa atualizar.
  DateTimeColumn get updatedAt => dateTime().clientDefault(utcNow)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('Category')
class Categories extends Table with BusinessColumns {
  TextColumn get name => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

class Products extends Table with BusinessColumns {
  /// Código no sistema de estoque da empresa.
  TextColumn get code => text()();
  TextColumn get categoryId => text().references(Categories, #id)();
  TextColumn get name => text()();
  TextColumn get description => text().withDefault(const Constant(''))();

  /// Asset do app (`assets/...`) ou arquivo baixado.
  TextColumn get imagePath => text().nullable()();

  IntColumn get unitsPerPack =>
      // ignore: recursive_getters
      integer().check(unitsPerPack.isBiggerThanValue(0))();
  IntColumn get unitPriceCents =>
      // ignore: recursive_getters
      integer().check(unitPriceCents.isBiggerOrEqualValue(0))();
  BoolColumn get active => boolean().withDefault(const Constant(true))();
}

class Clients extends Table with BusinessColumns {
  TextColumn get protocol => text()();

  /// Vazio até o login (M3); preenchido antes do primeiro envio.
  TextColumn get sellerId => text().nullable()();
  TextColumn get ownerName => text()();
  TextColumn get businessName => text()();
  TextColumn get street => text()();
  TextColumn get number => text()();
  TextColumn get neighborhood => text().nullable()();
  TextColumn get city => text()();
  TextColumn get state => text().nullable()();
  TextColumn get phone => text()();
  TextColumn get notes => text().nullable()();

  /// Aprovação pela administradora (esquema 6): `pending`, `approved`,
  /// `rejected` ou `merged`. Quem decide é o servidor; o aparelho só mostra.
  TextColumn get status => text().withDefault(const Constant('approved'))();

  /// Cliente mesclado: aponta para o que ficou. Some das listas.
  TextColumn get mergedInto => text().nullable()();
}

/// Rota de venda: um vendedor, um dia da semana (1 = segunda ... 7 =
/// domingo), uma cidade ou região (esquema 6). Nome da tabela: `routes`.
@DataClassName('RouteRow')
class SalesRoutes extends Table with BusinessColumns {
  @override
  String get tableName => 'routes';

  TextColumn get sellerId => text()();
  IntColumn get weekday => integer()();
  TextColumn get name => text()();
}

/// Cliente da rota, em ordem de posição (esquema 6).
@DataClassName('RouteStopRow')
class RouteStops extends Table with BusinessColumns {
  TextColumn get routeId => text().references(SalesRoutes, #id)();
  TextColumn get sellerId => text()();
  TextColumn get clientId => text().references(Clients, #id)();
  IntColumn get position => integer()();
}

/// Exclusão também sobe como `upsert`, com `deleted_at` preenchido.
enum OutboxOperation { upsert }

/// Fila do que falta enviar. Só existe no aparelho; a linha sai no sucesso.
@DataClassName('OutboxEntry')
class Outbox extends Table {
  /// Sequencial, para enviar na ordem em que foi gravado.
  IntColumn get id => integer().autoIncrement()();

  /// Nome da tabela de origem (`clients`, ...).
  TextColumn get entity => text()();
  TextColumn get recordId => text()();
  TextColumn get operation => textEnum<OutboxOperation>()();

  /// Registro em JSON.
  TextColumn get payload => text()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();

  /// Só tenta de novo a partir daqui (espera crescente). Vazio: já pode.
  DateTimeColumn get nextAttemptAt => dateTime().nullable()();

  /// Preenchido enquanto o envio está em curso: o pedido fica bloqueado.
  DateTimeColumn get sendingSince => dateTime().nullable()();

  /// O servidor rejeitou os dados: não tenta de novo até o registro mudar.
  BoolColumn get permanent => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().clientDefault(utcNow)();
}

/// Contadores locais, como o do protocolo do cliente.
@DataClassName('Counter')
class Counters extends Table {
  TextColumn get name => text()();
  IntColumn get value => integer()();

  @override
  Set<Column> get primaryKey => {name};
}

enum OrderStatus { confirmed, cancelled }

enum SaleUnit { pack, unit }

class Orders extends Table with BusinessColumns {
  /// Quem criou. Vazio até o login (M3), como no cliente.
  TextColumn get sellerId => text().nullable()();
  TextColumn get clientId => text().references(Clients, #id)();

  /// Sequencial por vendedor, gerado no aparelho.
  IntColumn get number => integer()();
  TextColumn get status => textEnum<OrderStatus>()();
  TextColumn get paymentMethod => text().nullable()();
  TextColumn get notes => text().nullable()();
  IntColumn get totalCents => integer()();
  DateTimeColumn get orderedAt => dateTime()();

  /// Cresce a cada edição feita depois do envio.
  IntColumn get revision => integer().withDefault(const Constant(0))();
  TextColumn get lastEditedBy => text().nullable()();
}

/// Copia nome, código e preços do momento da venda.
class OrderItems extends Table with BusinessColumns {
  TextColumn get orderId => text().references(Orders, #id)();
  TextColumn get productId => text().references(Products, #id)();
  TextColumn get productCode => text()();
  TextColumn get productName => text()();
  TextColumn get saleUnit => textEnum<SaleUnit>()();
  IntColumn get quantity =>
      // ignore: recursive_getters
      integer().check(quantity.isBiggerThanValue(0))();
  IntColumn get unitsPerPack =>
      // ignore: recursive_getters
      integer().check(unitsPerPack.isBiggerThanValue(0))();

  /// Preço de tabela por [saleUnit] (do fardo ou da unidade).
  IntColumn get listPriceCents => integer()();

  /// Preço praticado por [saleUnit].
  IntColumn get priceCents =>
      // ignore: recursive_getters
      integer().check(priceCents.isBiggerOrEqualValue(0))();
}

/// Pedido novo ainda não confirmado, em JSON. Só existe no aparelho: não tem
/// número, não vai para a `outbox` e é apagado ao confirmar ou descartar.
@DataClassName('SavedDraft')
class OrderDrafts extends Table {
  /// Há no máximo um rascunho.
  IntColumn get id => integer()();
  TextColumn get payload => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Estado do aparelho, em chave e valor: dono dos dados, sessão local e
/// (passo 4) marcadores de download. Só existe no aparelho.
@DataClassName('SyncStateEntry')
class SyncState extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
