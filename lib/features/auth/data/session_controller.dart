import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/database/device_state.dart';
import '../domain/auth_gateway.dart';
import '../domain/session_state.dart';

export '../domain/session_state.dart';

/// Servidor de autenticação. O `main` troca pelo Supabase quando há
/// configuração; os testes trocam por um falso.
final authGatewayProvider = Provider<AuthGateway>(
  (ref) => const UnconfiguredAuthGateway(),
);

final sessionProvider = AsyncNotifierProvider<SessionController, SessionState>(
  SessionController.new,
);

/// Login aceito pelo servidor, à espera de decidir o que fazer com os dados
/// de outro dono.
class _PendingLogin {
  const _PendingLogin(this.profile, this.email, this.counters);

  final Profile profile;
  final String email;
  final ServerCounters counters;
}

/// Sessão do vendedor no aparelho.
///
/// Quem está dentro é decidido pelo registro local (`sync_state`), não pelo
/// token do Supabase: sem internet o token não renova, e o vendedor continua
/// dentro. Só o botão "Sair" encerra a sessão local.
class SessionController extends AsyncNotifier<SessionState> {
  _PendingLogin? _pending;

  AppDatabase get _db => ref.read(databaseProvider);
  AuthGateway get _gateway => ref.read(authGatewayProvider);

  @override
  Future<SessionState> build() async {
    final subscription = ref
        .watch(authGatewayProvider)
        .sessionRevoked
        .listen((_) => unawaited(_onSessionRevoked()));
    ref.onDispose(subscription.cancel);
    return _readLocal();
  }

  Future<SessionState> _readLocal() async {
    final db = ref.read(databaseProvider);
    final userId = await db.readState(StateKeys.sessionUserId);
    if (userId == null) {
      return SignedOut(lastEmail: await db.readState(StateKeys.ownerEmail));
    }
    return SignedIn(
      userId: userId,
      name:
          await db.readState(StateKeys.sessionName) ??
          await db.readState(StateKeys.ownerName) ??
          '',
      email:
          await db.readState(StateKeys.sessionEmail) ??
          await db.readState(StateKeys.ownerEmail) ??
          '',
      role: UserRole.parse(await db.readState(StateKeys.sessionRole)),
      needsReauth: await db.readState(StateKeys.serverSessionLost) != null,
    );
  }

  /// Entra com e-mail e senha. Lança [AuthFailure] com a mensagem para a tela.
  ///
  /// A experiência depende do papel em `profiles`: a administradora entra na
  /// área dela sem tomar posse dos dados do aparelho. Para o vendedor, se o
  /// aparelho tiver dados de outro dono, o estado passa a [OwnerMismatch] e
  /// nada é gravado até [eraseAndContinue] ou [cancelLogin].
  Future<void> signIn({required String email, required String password}) async {
    final String userId;
    final Profile profile;
    ServerCounters? counters;
    try {
      userId = await _gateway.signIn(email: email, password: password);
      profile = await _gateway.myProfile();
      if (!profile.active) {
        throw const AuthFailure(AuthFailureKind.inactive);
      }
      if (!profile.isSeller && !profile.isAdmin) {
        throw const AuthFailure(AuthFailureKind.noProfile);
      }
      if (profile.isSeller) counters = await _gateway.myCounters();
    } on AuthFailure catch (failure) {
      if (failure.kind != AuthFailureKind.invalidCredentials) {
        await _gateway.signOut();
      }
      rethrow;
    }

    if (profile.isAdmin) {
      _pending = null;
      await _db.startAdminSession(
        userId: profile.id,
        name: profile.name,
        email: email.trim(),
      );
      state = AsyncData(await _readLocal());
      return;
    }

    _pending = _PendingLogin(profile, email.trim(), counters!);
    final owner = await _db.dataOwnerId();
    if (owner != null && owner != userId) {
      state = AsyncData(
        OwnerMismatch(
          userName: profile.name,
          previousOwnerName: await _db.readState(StateKeys.ownerName),
          pendingCount: await _db.pendingCount(),
        ),
      );
      return;
    }
    await _finishLogin();
  }

  /// Apaga os dados do dono anterior e conclui o login pendente.
  Future<void> eraseAndContinue() async {
    if (_pending == null) return;
    await _db.eraseSellerData();
    await _finishLogin();
  }

  /// Desiste do login pendente: sai no servidor e volta ao estado anterior.
  Future<void> cancelLogin() async {
    _pending = null;
    await _gateway.signOut();
    state = AsyncData(await _readLocal());
  }

  Future<void> _finishLogin() async {
    final pending = _pending!;
    _pending = null;
    await _db.claimDeviceData(
      userId: pending.profile.id,
      name: pending.profile.name,
      email: pending.email,
      serverOrderNumber: pending.counters.lastOrderNumber,
      serverClientProtocol: pending.counters.lastClientProtocol,
    );
    state = AsyncData(await _readLocal());
  }

  /// Sai da conta. Com algo ainda na `outbox`, não sai e devolve quantos
  /// registros faltam enviar (decisão 7 do plano do M3); senão, devolve 0.
  Future<int> signOut() async {
    final pending = await _db.pendingCount();
    if (pending > 0) return pending;
    await _gateway.signOut();
    await _db.endSession();
    state = AsyncData(await _readLocal());
    return 0;
  }

  /// Saída para quando tudo o que sobrou na `outbox` é erro permanente (o
  /// servidor recusou os dados e reenviar não resolve): apaga os dados do
  /// aparelho, inclusive o que não foi enviado, e sai. Recusa (devolve false)
  /// se ainda houver o que possa ser enviado.
  Future<bool> discardDataAndSignOut() async {
    final counts = await _db.outboxRecordCounts();
    if (counts.records != counts.permanent) return false;
    await _gateway.signOut();
    await _db.eraseSellerData();
    state = AsyncData(await _readLocal());
    return true;
  }

  /// O servidor invalidou a sessão: o vendedor continua dentro, trabalhando
  /// no aparelho, mas precisa entrar de novo para enviar.
  Future<void> _onSessionRevoked() async {
    final current = state.value;
    if (current is! SignedIn || current.needsReauth) return;
    await _db.writeState(StateKeys.serverSessionLost, '1');
    state = AsyncData(await _readLocal());
  }
}
