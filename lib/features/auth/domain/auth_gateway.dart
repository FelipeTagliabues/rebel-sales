/// Por que o login falhou.
enum AuthFailureKind {
  invalidCredentials,
  offline,
  noProfile,
  inactive,
  notConfigured,
  unknown,
}

class AuthFailure implements Exception {
  const AuthFailure(this.kind, [this.detail]);

  final AuthFailureKind kind;

  /// Mensagem técnica, só para depuração.
  final String? detail;

  /// Texto para a tela.
  String get message => switch (kind) {
    AuthFailureKind.invalidCredentials => 'E-mail ou senha incorretos.',
    AuthFailureKind.offline =>
      'Sem conexão com o servidor. Confira a internet e tente de novo.',
    AuthFailureKind.noProfile =>
      'Esta conta ainda não tem perfil no app. Fale com a administradora.',
    AuthFailureKind.inactive =>
      'Esta conta está desativada. Fale com a administradora.',
    AuthFailureKind.notConfigured =>
      'O app foi instalado sem a configuração do servidor. Gere o app com '
          '--dart-define-from-file=config/supabase.json.',
    AuthFailureKind.unknown => 'Não foi possível entrar. Tente de novo.',
  };

  @override
  String toString() => 'AuthFailure($kind, $detail)';
}

/// Perfil do usuário no servidor (tabela `profiles`).
class Profile {
  const Profile({
    required this.id,
    required this.name,
    required this.role,
    this.active = true,
    this.avatarPath,
  });

  final String id;
  final String name;

  /// `seller` ou `admin`.
  final String role;

  /// false: desativado pela administradora; não entra.
  final bool active;

  /// Foto no Storage (`<id>/avatar.jpg`), ou null.
  final String? avatarPath;

  bool get isSeller => role == 'seller';
  bool get isAdmin => role == 'admin';
}

/// Maiores números já usados pelo vendedor no servidor (`my_counters`).
class ServerCounters {
  const ServerCounters({
    required this.lastOrderNumber,
    required this.lastClientProtocol,
  });

  final int lastOrderNumber;
  final int lastClientProtocol;
}

/// Conversa com o servidor de autenticação. Erros sempre como [AuthFailure].
abstract interface class AuthGateway {
  /// Entra e devolve o id do usuário.
  Future<String> signIn({required String email, required String password});

  Future<Profile> myProfile();

  Future<ServerCounters> myCounters();

  /// Sai neste aparelho. Funciona sem internet e nunca lança erro.
  Future<void> signOut();

  /// Avisa quando o servidor invalidou a sessão (não quando o app pediu).
  Stream<void> get sessionRevoked;
}

/// Usado quando o app foi gerado sem `config/supabase.json`.
class UnconfiguredAuthGateway implements AuthGateway {
  const UnconfiguredAuthGateway();

  static const _failure = AuthFailure(AuthFailureKind.notConfigured);

  @override
  Future<String> signIn({required String email, required String password}) =>
      Future.error(_failure);

  @override
  Future<Profile> myProfile() => Future.error(_failure);

  @override
  Future<ServerCounters> myCounters() => Future.error(_failure);

  @override
  Future<void> signOut() async {}

  @override
  Stream<void> get sessionRevoked => const Stream.empty();
}
