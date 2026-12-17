import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

/// O que fazer com uma linha da `outbox` cujo envio falhou.
enum SendFailure {
  /// Tentar de novo depois, com espera crescente.
  retry,

  /// O servidor rejeitou os dados; reenviar igual não resolve. Fica visível
  /// para o vendedor.
  permanent,
}

/// Classifica um erro do envio (decisão de 16/12/2026).
///
/// Qualquer falha de requisição é tratada como offline (CLAUDE.md). Só é
/// permanente o que o banco rejeita pelos dados. Em particular:
/// - 23505 (chave duplicada) é `retry`: dois envios simultâneos do mesmo
///   pedido batem na chave primária, e no reenvio `submit_order` já enxerga o
///   pedido e responde `applied`;
/// - 23503 (chave estrangeira) é `retry`: o cliente do pedido ainda não
///   chegou ao servidor;
/// - classe 40 (conflito de transação, deadlock) é `retry`.
SendFailure classifySendError(Object error) {
  if (error is! PostgrestException) return SendFailure.retry;
  final code = error.code ?? '';
  if (code.startsWith('22') || code.startsWith('42')) {
    return SendFailure.permanent; // dado inválido, sem permissão (RLS)
  }
  return switch (code) {
    '23502' || '23514' || 'P0001' => SendFailure.permanent,
    _ => SendFailure.retry,
  };
}
