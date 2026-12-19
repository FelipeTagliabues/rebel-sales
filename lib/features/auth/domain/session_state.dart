/// Quem está usando o app neste aparelho.
sealed class SessionState {
  const SessionState();
}

/// Ninguém dentro: mostra o login.
class SignedOut extends SessionState {
  const SignedOut({this.lastEmail});

  /// E-mail do dono dos dados, para preencher o login.
  final String? lastEmail;
}

/// Vendedor dentro. Vale sem internet.
class SignedIn extends SessionState {
  const SignedIn({
    required this.userId,
    required this.name,
    required this.email,
    this.needsReauth = false,
  });

  final String userId;
  final String name;
  final String email;

  /// O servidor invalidou a sessão: os pedidos continuam sendo gravados no
  /// aparelho, mas é preciso entrar de novo para enviá-los.
  final bool needsReauth;
}

/// O servidor aceitou o login, mas o aparelho tem dados de outro vendedor.
class OwnerMismatch extends SessionState {
  const OwnerMismatch({
    required this.userName,
    required this.previousOwnerName,
    required this.pendingCount,
  });

  final String userName;
  final String? previousOwnerName;

  /// Registros do dono anterior ainda não enviados.
  final int pendingCount;
}
