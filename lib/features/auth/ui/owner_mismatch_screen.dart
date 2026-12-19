import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/buttons.dart';
import '../../../core/ui/confirm_dialog.dart';
import '../../../core/ui/responsive.dart';
import '../data/session_controller.dart';

/// Outro vendedor entrou num aparelho com dados de um dono anterior.
/// Nunca troca o dono em silêncio: ou sai, ou apaga os dados locais.
class OwnerMismatchScreen extends ConsumerStatefulWidget {
  const OwnerMismatchScreen({super.key});

  @override
  ConsumerState<OwnerMismatchScreen> createState() =>
      _OwnerMismatchScreenState();
}

class _OwnerMismatchScreenState extends ConsumerState<OwnerMismatchScreen> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _erase(OwnerMismatch mismatch) async {
    final pending = mismatch.pendingCount;
    final ok = await confirm(
      context,
      title: 'Apagar os dados deste aparelho?',
      action: 'Apagar e continuar',
      message: pending == 0
          ? 'Clientes e pedidos do vendedor anterior saem deste aparelho. '
                'Tudo já foi enviado ao servidor.'
          : pending == 1
          ? '1 registro não enviado ao servidor será perdido. '
                'Isto não pode ser desfeito.'
          : '$pending registros não enviados ao servidor serão perdidos. '
                'Isto não pode ser desfeito.',
    );
    if (!ok || !mounted) return;
    await _run(ref.read(sessionProvider.notifier).eraseAndContinue);
  }

  @override
  Widget build(BuildContext context) {
    final mismatch = ref.watch(sessionProvider).value;
    if (mismatch is! OwnerMismatch) return const Scaffold();
    final theme = Theme.of(context);
    final previous = mismatch.previousOwnerName ?? 'outro vendedor';
    final pending = mismatch.pendingCount;

    return Scaffold(
      appBar: AppBar(title: const Text('Aparelho em uso')),
      body: SafeArea(
        child: ContentWidth(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Icon(
                Icons.phonelink_lock_outlined,
                size: AppSizes.emptyIcon,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Este aparelho tem dados de $previous.',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Para entrar como ${mismatch.userName}, é preciso apagar os '
                'clientes e pedidos dele deste aparelho. O catálogo fica.',
                style: theme.textTheme.bodyMedium,
              ),
              if (pending > 0) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  pending == 1
                      ? 'Atenção: 1 registro ainda não foi enviado. Se '
                            'possível, saia e deixe $previous entrar para '
                            'enviar antes.'
                      : 'Atenção: $pending registros ainda não foram '
                            'enviados. Se possível, saia e deixe $previous '
                            'entrar para enviar antes.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: 'Sair',
                icon: Icons.logout,
                busy: _busy,
                onPressed: () =>
                    _run(ref.read(sessionProvider.notifier).cancelLogin),
              ),
              const SizedBox(height: AppSpacing.sm),
              SecondaryButton(
                label: 'Apagar os dados deste aparelho',
                icon: Icons.delete_outline,
                destructive: true,
                onPressed: _busy ? null : () => _erase(mismatch),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
