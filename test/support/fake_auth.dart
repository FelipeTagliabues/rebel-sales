import 'dart:async';

import 'package:rebel_sales/core/database/app_database.dart';
import 'package:rebel_sales/core/database/device_state.dart';
import 'package:rebel_sales/features/auth/domain/auth_gateway.dart';

/// Conta conhecida pelo servidor falso.
class FakeAccount {
  const FakeAccount({
    required this.id,
    required this.name,
    required this.email,
    this.password = 'senha',
    this.role = 'seller',
    this.lastOrderNumber = 0,
    this.lastClientProtocol = 0,
    this.active = true,
  });

  final String id;
  final String name;
  final String email;
  final String password;
  final String role;
  final int lastOrderNumber;
  final int lastClientProtocol;
  final bool active;
}

const seller = FakeAccount(
  id: 'seller-1',
  name: 'Vendedor',
  email: 'vendedor@exemplo.com',
);

const otherSeller = FakeAccount(
  id: 'seller-2',
  name: 'Vendedor de teste',
  email: 'teste@exemplo.com',
);

const admin = FakeAccount(
  id: 'admin-1',
  name: 'Administradora',
  email: 'admin@exemplo.com',
  role: 'admin',
);

/// Servidor de autenticação em memória.
class FakeAuthGateway implements AuthGateway {
  FakeAuthGateway({this.accounts = const [seller, otherSeller, admin]});

  final List<FakeAccount> accounts;

  /// Simula estar sem internet.
  bool offline = false;

  FakeAccount? current;
  int signOutCalls = 0;
  final _revoked = StreamController<void>.broadcast();

  void _checkOnline() {
    if (offline) throw const AuthFailure(AuthFailureKind.offline);
  }

  @override
  Future<String> signIn({
    required String email,
    required String password,
  }) async {
    _checkOnline();
    final account = accounts
        .where((a) => a.email == email.trim() && a.password == password)
        .firstOrNull;
    if (account == null) {
      throw const AuthFailure(AuthFailureKind.invalidCredentials);
    }
    current = account;
    return account.id;
  }

  @override
  Future<Profile> myProfile() async {
    _checkOnline();
    final account = current!;
    return Profile(
      id: account.id,
      name: account.name,
      role: account.role,
      active: account.active,
    );
  }

  @override
  Future<ServerCounters> myCounters() async {
    _checkOnline();
    final account = current!;
    return ServerCounters(
      lastOrderNumber: account.lastOrderNumber,
      lastClientProtocol: account.lastClientProtocol,
    );
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    current = null;
  }

  /// O servidor invalida a sessão (refresh token recusado).
  void revokeSession() {
    current = null;
    _revoked.add(null);
  }

  @override
  Stream<void> get sessionRevoked => _revoked.stream;
}

/// Deixa o aparelho como depois do login de [account].
Future<void> signInLocally(AppDatabase db, [FakeAccount account = seller]) {
  if (account.role == 'admin') {
    return db.startAdminSession(
      userId: account.id,
      name: account.name,
      email: account.email,
    );
  }
  return db.claimDeviceData(
    userId: account.id,
    name: account.name,
    email: account.email,
    serverOrderNumber: 0,
    serverClientProtocol: 0,
  );
}
