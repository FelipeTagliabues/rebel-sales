import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/core/database/app_database.dart';
import 'package:rebel_sales/core/database/database_provider.dart';
import 'package:rebel_sales/core/database/device_state.dart';
import 'package:rebel_sales/features/auth/data/session_controller.dart';
import 'package:rebel_sales/features/auth/domain/auth_gateway.dart';
import 'package:rebel_sales/features/clients/data/client_repository.dart';

import 'package:rebel_sales/features/clients/domain/client_input.dart';

import '../../support/fake_auth.dart';
import '../../support/test_app.dart';

const clientInput = ClientInput(
  ownerName: 'Maria da Silva',
  businessName: 'Mercado Central',
  street: 'Rua A',
  number: '10',
  city: 'Campinas',
  phone: '19999990000',
);

void main() {
  late AppDatabase db;
  late FakeAuthGateway auth;
  late ProviderContainer container;

  /// Abre o app de novo, com o mesmo banco.
  Future<SessionState> start() {
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        authGatewayProvider.overrideWithValue(auth),
      ],
    );
    addTearDown(container.dispose);
    return container.read(sessionProvider.future);
  }

  SessionController controller() => container.read(sessionProvider.notifier);
  SessionState? current() => container.read(sessionProvider).value;

  Future<void> signIn(FakeAccount account) =>
      controller().signIn(email: account.email, password: account.password);

  Matcher failsWith(AuthFailureKind kind) =>
      throwsA(isA<AuthFailure>().having((f) => f.kind, 'kind', kind));

  setUp(() {
    db = memoryDatabase();
    auth = FakeAuthGateway();
  });
  tearDown(() => db.close());

  test('aparelho novo abre fora da sessão', () async {
    expect(await start(), isA<SignedOut>());
  });

  test('entra e continua dentro ao reabrir, mesmo sem internet', () async {
    await start();
    await signIn(seller);

    expect(
      current(),
      isA<SignedIn>()
          .having((s) => s.userId, 'userId', seller.id)
          .having((s) => s.name, 'name', seller.name),
    );

    auth.offline = true;
    container.dispose();
    final reopened = await start();
    expect(reopened, isA<SignedIn>());
    expect((reopened as SignedIn).needsReauth, isFalse);
  });

  test('senha errada não entra', () async {
    await start();
    await expectLater(
      controller().signIn(email: seller.email, password: 'errada'),
      failsWith(AuthFailureKind.invalidCredentials),
    );
    expect(current(), isA<SignedOut>());
  });

  test('sem internet não entra, e avisa', () async {
    await start();
    auth.offline = true;
    await expectLater(signIn(seller), failsWith(AuthFailureKind.offline));
    expect(current(), isA<SignedOut>());
    expect(await db.dataOwnerId(), isNull);
  });

  test(
    'a administradora entra na área dela sem tomar posse do aparelho',
    () async {
      await start();
      await signIn(admin);
      final session = current();
      expect(session, isA<SignedIn>());
      session as SignedIn;
      expect(session.isAdmin, isTrue);
      expect(session.name, admin.name);
      expect(session.email, admin.email);
      expect(await db.dataOwnerId(), isNull);
    },
  );

  test('conta desativada não entra, e avisa', () async {
    auth = FakeAuthGateway(
      accounts: [
        const FakeAccount(
          id: 'seller-9',
          name: 'Desativado',
          email: 'off@exemplo.com',
          active: false,
        ),
      ],
    );
    await start();
    await expectLater(
      controller().signIn(email: 'off@exemplo.com', password: 'senha'),
      failsWith(AuthFailureKind.inactive),
    );
    expect(current(), isA<SignedOut>());
    expect(auth.current, isNull);
  });

  test('vendedor depois da administradora vira dono dos dados', () async {
    await start();
    await signIn(admin);
    expect(await controller().signOut(), 0);
    await signIn(seller);
    final session = current() as SignedIn;
    expect(session.isAdmin, isFalse);
    expect(session.name, seller.name);
    expect(await db.dataOwnerId(), seller.id);
  });

  test('retoma os contadores do servidor no login', () async {
    auth = FakeAuthGateway(
      accounts: [
        const FakeAccount(
          id: 'seller-1',
          name: 'Vendedor',
          email: 'v@exemplo.com',
          lastOrderNumber: 12,
          lastClientProtocol: 3,
        ),
      ],
    );
    await start();
    await controller().signIn(email: 'v@exemplo.com', password: 'senha');

    final client = await ClientRepository(db).create(clientInput);
    expect(client.protocol, 'C-0004');
    expect(client.sellerId, 'seller-1');
  });

  group('aparelho com dados de outro vendedor', () {
    setUp(() async {
      await signInLocally(db, seller);
      await ClientRepository(db).create(clientInput); // pendente na outbox
      await db.deleteState(StateKeys.sessionUserId); // saiu (simulado)
    });

    test('bloqueia sem gravar nada', () async {
      await start();
      await signIn(otherSeller);

      expect(
        current(),
        isA<OwnerMismatch>()
            .having((s) => s.previousOwnerName, 'anterior', seller.name)
            .having((s) => s.pendingCount, 'pendentes', 1),
      );
      expect(await db.dataOwnerId(), seller.id);
      expect(await db.readState(StateKeys.sessionUserId), isNull);
    });

    test('"Sair" desiste e mantém os dados', () async {
      await start();
      await signIn(otherSeller);
      await controller().cancelLogin();

      expect(current(), isA<SignedOut>());
      expect(auth.current, isNull);
      expect(await db.select(db.clients).get(), hasLength(1));
      expect(await db.dataOwnerId(), seller.id);
    });

    test('apagar os dados entra como o novo vendedor', () async {
      await start();
      await signIn(otherSeller);
      await controller().eraseAndContinue();

      expect(
        current(),
        isA<SignedIn>().having((s) => s.userId, 'userId', otherSeller.id),
      );
      expect(await db.select(db.clients).get(), isEmpty);
      expect(await db.pendingCount(), 0);
      expect(await db.dataOwnerId(), otherSeller.id);
    });

    test('o mesmo dono entra direto', () async {
      await start();
      await signIn(seller);

      expect(current(), isA<SignedIn>());
      expect(await db.select(db.clients).get(), hasLength(1));
    });
  });

  group('sair', () {
    test('bloqueado enquanto houver algo na outbox', () async {
      await start();
      await signIn(seller);
      await ClientRepository(db).create(clientInput);

      expect(await controller().signOut(), 1);
      expect(current(), isA<SignedIn>());
      expect(auth.signOutCalls, 0);
    });

    test(
      'sair apagando os dados só vale com tudo em erro permanente',
      () async {
        await start();
        await signIn(seller);
        final sent = await ClientRepository(db).create(clientInput);
        await ClientRepository(db).create(clientInput);
        await (db.update(db.outbox)..where((o) => o.recordId.equals(sent.id)))
            .write(const OutboxCompanion(permanent: Value(true)));

        // Ainda há um registro que pode ser enviado: recusa.
        expect(await controller().discardDataAndSignOut(), isFalse);
        expect(current(), isA<SignedIn>());
        expect(await db.select(db.clients).get(), hasLength(2));

        await db
            .update(db.outbox)
            .write(const OutboxCompanion(permanent: Value(true)));
        expect(await controller().discardDataAndSignOut(), isTrue);
        expect(current(), isA<SignedOut>());
        expect(auth.signOutCalls, 1);
        expect(await db.select(db.clients).get(), isEmpty);
        expect(await db.pendingCount(), 0);
        expect(await db.dataOwnerId(), isNull);
      },
    );

    test('com a outbox vazia, sai e lembra o e-mail', () async {
      await start();
      await signIn(seller);

      expect(await controller().signOut(), 0);
      expect(
        current(),
        isA<SignedOut>().having((s) => s.lastEmail, 'e-mail', seller.email),
      );
      expect(auth.signOutCalls, 1);
      // Os dados continuam do mesmo dono.
      expect(await db.dataOwnerId(), seller.id);
    });
  });

  test('sessão invalidada pelo servidor: continua dentro e pede para entrar '
      'de novo', () async {
    await start();
    await signIn(seller);

    auth.revokeSession();
    await pumpEventQueue();

    expect(
      current(),
      isA<SignedIn>().having((s) => s.needsReauth, 'reauth', isTrue),
    );

    container.dispose();
    expect((await start() as SignedIn).needsReauth, isTrue);

    await signIn(seller);
    expect((current()! as SignedIn).needsReauth, isFalse);
  });
}
