import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_sales/core/sync/sync_errors.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

PostgrestException postgrest(String? code) =>
    PostgrestException(message: 'erro', code: code);

void main() {
  group('tentar de novo', () {
    test('chave duplicada (23505): no reenvio o pedido já existe', () {
      expect(classifySendError(postgrest('23505')), SendFailure.retry);
    });

    test('chave estrangeira (23503): o cliente ainda não chegou', () {
      expect(classifySendError(postgrest('23503')), SendFailure.retry);
    });

    test('conflito de transação e deadlock', () {
      expect(classifySendError(postgrest('40001')), SendFailure.retry);
      expect(classifySendError(postgrest('40P01')), SendFailure.retry);
    });

    test('token expirado, erro do servidor e código ausente', () {
      expect(classifySendError(postgrest('PGRST301')), SendFailure.retry);
      expect(classifySendError(postgrest('503')), SendFailure.retry);
      expect(classifySendError(postgrest(null)), SendFailure.retry);
    });

    test('qualquer falha de rede é offline', () {
      expect(
        classifySendError(const SocketException('sem rede')),
        SendFailure.retry,
      );
      expect(classifySendError(TimeoutException('lento')), SendFailure.retry);
      expect(
        classifySendError(AuthRetryableFetchException()),
        SendFailure.retry,
      );
    });
  });

  group('permanente: o servidor rejeitou os dados', () {
    for (final code in ['23514', '23502', '22P02', '42501', 'P0001']) {
      test(code, () {
        expect(classifySendError(postgrest(code)), SendFailure.permanent);
      });
    }
  });
}
