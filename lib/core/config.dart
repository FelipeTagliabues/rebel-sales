/// Endereço e chave pública do servidor, vindos de `config/supabase.json`
/// na hora de gerar o app (`--dart-define-from-file`). Nunca no código.
abstract final class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  /// Chave pública (*publishable*). A chave secreta nunca entra no app.
  static const supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static bool get isConfigured =>
      supabaseUrl.startsWith('https://') && supabaseKey.isNotEmpty;
}
