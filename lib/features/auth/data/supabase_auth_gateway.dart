import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/auth_gateway.dart';

/// [AuthGateway] sobre o Supabase. A sessão do Supabase fica guardada pelo
/// próprio pacote; o app não depende dela para continuar dentro (ver
/// `SessionController`).
class SupabaseAuthGateway implements AuthGateway {
  SupabaseAuthGateway(this._client);

  final SupabaseClient _client;

  static const _timeout = Duration(seconds: 20);

  @override
  Future<String> signIn({required String email, required String password}) {
    return _guard(() async {
      final response = await _client.auth
          .signInWithPassword(email: email.trim(), password: password)
          .timeout(_timeout);
      final user = response.user;
      if (user == null) {
        throw const AuthFailure(AuthFailureKind.unknown, 'sem usuário');
      }
      return user.id;
    });
  }

  @override
  Future<Profile> myProfile() {
    return _guard(() async {
      final userId = _client.auth.currentUser?.id;
      if (userId == null) {
        throw const AuthFailure(AuthFailureKind.unknown, 'sem sessão');
      }
      final row = await _client
          .from('profiles')
          .select('id, name, role, active, avatar_path')
          .eq('id', userId)
          .isFilter('deleted_at', null)
          .maybeSingle()
          .timeout(_timeout);
      if (row == null) {
        throw const AuthFailure(AuthFailureKind.noProfile, 'sem perfil');
      }
      return Profile(
        id: row['id'] as String,
        name: row['name'] as String,
        role: row['role'] as String,
        active: row['active'] as bool? ?? true,
        avatarPath: row['avatar_path'] as String?,
      );
    });
  }

  @override
  Future<ServerCounters> myCounters() {
    return _guard(() async {
      final rows = await _client
          .rpc<List<dynamic>>('my_counters')
          .timeout(_timeout);
      final row = rows.single as Map<String, dynamic>;
      return ServerCounters(
        lastOrderNumber: (row['last_order_number'] as num).toInt(),
        lastClientProtocol: (row['last_client_protocol'] as num).toInt(),
      );
    });
  }

  @override
  Future<void> signOut() async {
    try {
      // Escopo local: apaga a sessão do aparelho antes de chamar a rede.
      await _client.auth.signOut(scope: SignOutScope.local).timeout(_timeout);
    } catch (_) {
      // Sem internet a sessão já foi apagada no aparelho; basta.
    }
  }

  @override
  Stream<void> get sessionRevoked => _client.auth.onAuthStateChange
      .handleError((Object _) {}) // erros de renovação: tratados como offline
      .where(
        (state) =>
            state.event == AuthChangeEvent.signedOut &&
            state.signOutReason != SignOutReason.userInitiated,
      );

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on AuthFailure {
      rethrow;
    } on AuthRetryableFetchException catch (e) {
      throw AuthFailure(AuthFailureKind.offline, e.message);
    } on AuthApiException catch (e) {
      final wrongPassword =
          e.code == 'invalid_credentials' || e.statusCode == '400';
      throw AuthFailure(
        wrongPassword
            ? AuthFailureKind.invalidCredentials
            : AuthFailureKind.unknown,
        e.message,
      );
    } on PostgrestException catch (e) {
      throw AuthFailure(AuthFailureKind.unknown, '${e.code}: ${e.message}');
    } catch (e) {
      // Rede, tempo esgotado ou qualquer outra falha de requisição: offline.
      throw AuthFailure(AuthFailureKind.offline, '$e');
    }
  }
}
