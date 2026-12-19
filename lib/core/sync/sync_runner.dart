import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/session_controller.dart';
import '../database/database_provider.dart';
import '../database/device_state.dart';
import 'download_engine.dart';
import 'sync_engine.dart';
import 'sync_gateway.dart';

/// Servidor do envio. O `main` troca pelo Supabase quando há configuração;
/// os testes trocam por um falso.
final syncGatewayProvider = Provider<SyncGateway>(
  (ref) => const UnconfiguredSyncGateway(),
);

final syncEngineProvider = Provider<SyncEngine>(
  (ref) =>
      SyncEngine(ref.watch(databaseProvider), ref.watch(syncGatewayProvider)),
);

final downloadEngineProvider = Provider<DownloadEngine>(
  (ref) => DownloadEngine(
    ref.watch(databaseProvider),
    ref.watch(syncGatewayProvider),
  ),
);

/// Dispara o envio: ao entrar, quando a `outbox` muda e de tempos em tempos
/// (o que está em espera volta a ser tentado). Só roda com vendedor dentro,
/// com sessão válida no servidor e com servidor configurado.
class SyncRunner {
  SyncRunner(this._ref);

  static const _interval = Duration(seconds: 20);
  static const _pullInterval = Duration(minutes: 5);
  static const _debounce = Duration(milliseconds: 400);

  final Ref _ref;
  Timer? _timer;
  Timer? _pullTimer;
  Timer? _pending;
  StreamSubscription<Object?>? _outboxSub;
  bool _disposed = false;

  Future<void> start() async {
    final engine = _ref.read(syncEngineProvider);
    await engine.recoverInterrupted();
    if (_disposed) return;
    final db = _ref.read(databaseProvider);
    _outboxSub = db.select(db.outbox).watch().listen((_) => _schedule());
    _timer = Timer.periodic(_interval, (_) => unawaited(tick()));
    _pullTimer = Timer.periodic(_pullInterval, (_) => unawaited(pullNow()));
    unawaited(cycle());
  }

  /// Tique do relógio: só tenta enviar se houver linha na `outbox`. Devolve
  /// se rodou um ciclo.
  Future<bool> tick() async {
    if (_disposed || await _ref.read(databaseProvider).pendingCount() == 0) {
      return false;
    }
    await runNow();
    return true;
  }

  void _schedule() {
    _pending?.cancel();
    _pending = Timer(_debounce, () => unawaited(runNow()));
  }

  bool get _canSend {
    final session = _ref.read(sessionProvider).value;
    return session is SignedIn && !session.needsReauth;
  }

  /// Roda um ciclo agora. Se já houver um em andamento, nada acontece: a
  /// mudança seguinte na `outbox` ou o próximo tique do relógio cobre o resto.
  Future<void> runNow({bool force = false}) async {
    if (_disposed || !_canSend) return;
    final report = await _ref.read(syncEngineProvider).run(force: force);
    // Envio recusado por `conflict`: baixa já a versão do servidor.
    if (report.conflicts > 0) await pullNow();
  }

  /// Baixa o que mudou no servidor.
  Future<void> pullNow() async {
    if (_disposed || !_canSend) return;
    await _ref.read(downloadEngineProvider).run();
  }

  /// Envia o que está na fila e depois baixa as novidades.
  Future<void> cycle({bool force = false}) async {
    await runNow(force: force);
    await pullNow();
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _pullTimer?.cancel();
    _pending?.cancel();
    unawaited(_outboxSub?.cancel());
  }
}

/// Liga o envio quando há servidor configurado. Observado pelo app.
final syncRunnerProvider = Provider<SyncRunner?>((ref) {
  if (ref.watch(syncGatewayProvider) is UnconfiguredSyncGateway) return null;
  final runner = SyncRunner(ref);
  ref.onDispose(runner.dispose);
  unawaited(runner.start());
  // Entrar (ou entrar de novo depois de a sessão cair) tenta enviar já.
  ref.listen(sessionProvider, (_, _) => unawaited(runner.cycle()));
  return runner;
});
