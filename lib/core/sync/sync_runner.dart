import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/session_controller.dart';
import '../database/database_provider.dart';
import '../database/device_state.dart';
import 'download_engine.dart';
import 'sync_engine.dart';
import 'sync_gateway.dart';

/// Servidor do envio e do download. O `main` troca pelo Supabase quando há
/// configuração; os testes trocam por um falso.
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

/// DICA de rede: emite quando o sistema diz que há alguma conexão. Não prova
/// que a internet funciona; uma falha de requisição continua valendo como
/// estar offline. Os testes trocam por um `StreamController`.
final connectivityHintProvider = Provider<Stream<void>>(
  (ref) => Connectivity().onConnectivityChanged
      .where((results) => results.any((r) => r != ConnectivityResult.none))
      .map((_) {}),
);

/// Há um ciclo de sincronização em andamento (para o botão da Início).
final syncActivityProvider = NotifierProvider<SyncActivity, bool>(
  SyncActivity.new,
);

class SyncActivity extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool active) => state = active;
}

/// Quando sincronizar, sem gastar bateria à toa.
///
/// Nada de relógio batendo à toa: o envio é disparado por fatos.
/// - **Envio:** a `outbox` mudou; a rede voltou (dica do sistema); o vendedor
///   entrou; o botão "Sincronizar agora"; e uma única tentativa agendada para
///   a hora da próxima nova tentativa da fila (nenhum timer se a fila está
///   vazia ou só tem erro permanente).
/// - **Download:** ao abrir o app, ao voltar para ele (no máximo a cada 2
///   min), quando a rede volta, depois de um `conflict`, no botão e a cada
///   15 min com o app aberto.
///
/// Só roda com vendedor (nunca com a administradora) dentro, sessão válida
/// no servidor e servidor configurado.
class SyncRunner {
  SyncRunner(this._ref);

  static const _pullInterval = Duration(minutes: 15);
  static const _resumeSpacing = Duration(minutes: 2);
  static const _debounce = Duration(milliseconds: 400);
  static const _networkDebounce = Duration(seconds: 1);

  final Ref _ref;
  Timer? _pullTimer;
  Timer? _debounceTimer;
  Timer? _networkTimer;
  Timer? _retryTimer;
  StreamSubscription<Object?>? _outboxSub;
  StreamSubscription<void>? _networkSub;
  AppLifecycleListener? _lifecycle;
  DateTime? _lastPull;
  bool _disposed = false;

  Future<void> start() async {
    await _ref.read(syncEngineProvider).recoverInterrupted();
    if (_disposed) return;
    final db = _ref.read(databaseProvider);
    _outboxSub = db.select(db.outbox).watch().listen((_) => _scheduleSend());
    _networkSub = _ref.read(connectivityHintProvider).listen((_) {
      _networkTimer?.cancel();
      _networkTimer = Timer(
        _networkDebounce,
        () => unawaited(cycle(force: true)),
      );
    });
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_onResume()));
    _pullTimer = Timer.periodic(_pullInterval, (_) => unawaited(pullNow()));
    unawaited(cycle());
  }

  void _scheduleSend() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounce, () => unawaited(runNow()));
  }

  Future<void> _onResume() async {
    final last = _lastPull;
    if (last != null && DateTime.now().difference(last) < _resumeSpacing) {
      return;
    }
    await cycle();
  }

  bool get _canSend {
    final session = _ref.read(sessionProvider).value;
    // Só o vendedor tem `outbox`: com a administradora dentro, nada sobe
    // nem desce para o banco do aparelho.
    return session is SignedIn && !session.isAdmin && !session.needsReauth;
  }

  /// Envio automático ligado neste aparelho (o padrão). Desligado, a fila só
  /// sai pelos botões "Enviar pedidos pendentes" e "Sincronizar agora".
  Future<bool> autoSendOn() async =>
      await _ref.read(databaseProvider).readState(StateKeys.autoSendOff) ==
      null;

  /// Envia o que está na fila. Devolve null se não pôde rodar. Sem
  /// [manual], respeita o envio automático desligado.
  Future<SyncReport?> runNow({bool force = false, bool manual = false}) async {
    if (_disposed || !_canSend) return null;
    if (!manual && !await autoSendOn()) return null;
    if (_disposed) return null;
    final report = await _ref.read(syncEngineProvider).run(force: force);
    if (_disposed) return report;
    // Envio recusado por `conflict`: baixa já a versão do servidor.
    if (report.conflicts > 0) await pullNow();
    await armRetry();
    return report;
  }

  /// Baixa o que mudou no servidor. Devolve null se não pôde rodar.
  Future<DownloadReport?> pullNow() async {
    if (_disposed || !_canSend) return null;
    _lastPull = DateTime.now();
    return _ref.read(downloadEngineProvider).run();
  }

  /// Envia o que está na fila (se o envio automático estiver ligado ou se for
  /// [manual]) e depois baixa as novidades. Guarda a hora da última
  /// sincronização quando envio e download deram certo.
  Future<void> cycle({bool force = false, bool manual = false}) async {
    if (_disposed || !_canSend) return;
    _ref.read(syncActivityProvider.notifier).set(true);
    try {
      final up = await runNow(force: force, manual: manual);
      final down = await pullNow();
      if (up == null || down == null || _disposed) return;
      if (!up.offline && up.failed == 0 && !down.failed) {
        await _ref
            .read(databaseProvider)
            .writeState(
              StateKeys.lastSyncAt,
              DateTime.now().toUtc().toIso8601String(),
            );
      }
    } finally {
      if (!_disposed) _ref.read(syncActivityProvider.notifier).set(false);
    }
  }

  /// Botão "Sincronizar agora": envia (mesmo com o automático desligado),
  /// ignorando a espera crescente, e baixa.
  Future<void> syncNow() => cycle(force: true, manual: true);

  /// Botão "Enviar pedidos pendentes": só o envio, já, ignorando a espera
  /// crescente e o envio automático desligado.
  Future<SyncReport?> sendPendingNow() async {
    if (_disposed || !_canSend) return null;
    _ref.read(syncActivityProvider.notifier).set(true);
    try {
      return await runNow(force: true, manual: true);
    } finally {
      if (!_disposed) _ref.read(syncActivityProvider.notifier).set(false);
    }
  }

  /// Agenda uma única tentativa para a hora da próxima nova tentativa da
  /// fila. Sem nova tentativa marcada, não há timer.
  Future<void> armRetry() async {
    _retryTimer?.cancel();
    _retryTimer = null;
    if (_disposed) return;
    final at = await _ref.read(databaseProvider).nextRetryAt();
    if (at == null || _disposed) return;
    final wait = at.difference(DateTime.now().toUtc());
    _retryTimer = Timer(
      wait < const Duration(seconds: 1) ? const Duration(seconds: 1) : wait,
      () => unawaited(runNow()),
    );
  }

  void dispose() {
    _disposed = true;
    _pullTimer?.cancel();
    _debounceTimer?.cancel();
    _networkTimer?.cancel();
    _retryTimer?.cancel();
    unawaited(_outboxSub?.cancel());
    unawaited(_networkSub?.cancel());
    _lifecycle?.dispose();
  }
}

/// Liga o envio quando há servidor configurado. Observado pelo app; é `null`
/// sem servidor (testes de tela, app sem configuração).
final syncRunnerProvider = Provider<SyncRunner?>((ref) {
  if (ref.watch(syncGatewayProvider) is UnconfiguredSyncGateway) return null;
  final runner = SyncRunner(ref);
  ref.onDispose(runner.dispose);
  unawaited(runner.start());
  // Entrar (ou entrar de novo depois de a sessão cair) sincroniza já.
  ref.listen(sessionProvider, (_, _) => unawaited(runner.cycle()));
  return runner;
});
