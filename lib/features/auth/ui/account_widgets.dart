import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/routes.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_card.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/database/device_state.dart';
import '../../../core/sync/sync_runner.dart';
import '../../../core/ui/confirm_dialog.dart';
import '../data/session_controller.dart';

/// Menu da conta na barra da Início: quem está dentro e "Sair".
class AccountMenuButton extends ConsumerWidget {
  const AccountMenuButton({super.key});

  /// "Sair" só funciona com a `outbox` vazia. Com algo ainda na fila, explica;
  /// se só sobrou erro permanente, oferece apagar os dados do aparelho.
  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final session = ref.read(sessionProvider.notifier);
    final pending = await session.signOut();
    if (pending == 0 || !context.mounted) return;
    final counts = await ref.read(databaseProvider).outboxRecordCounts();
    if (!context.mounted) return;
    final onlyPermanent =
        counts.records > 0 && counts.records == counts.permanent;

    final choice = await showDialog<_ExitChoice>(
      context: context,
      builder: (context) => onlyPermanent
          ? _DiscardDialog(counts.permanent)
          : _BlockedDialog(
              records: counts.records == 0 ? pending : counts.records,
              permanent: counts.permanent,
              canSync: ref.read(syncRunnerProvider) != null,
            ),
    );
    if (!context.mounted) return;
    switch (choice) {
      case _ExitChoice.details:
        await context.push(Routes.sync);
      case _ExitChoice.syncNow:
        await ref.read(syncRunnerProvider)?.syncNow();
      case _ExitChoice.discard:
        final ok = await confirm(
          context,
          title:
              'Apagar e perder ${counts.permanent} '
              '${counts.permanent == 1 ? 'registro' : 'registros'}?',
          message:
              'Os dados deste aparelho serão apagados e o que o servidor '
              'recusou nunca será enviado. Não dá para desfazer.',
          action: 'Sim, apagar e sair',
        );
        if (ok) await session.discardDataAndSignOut();
      case _ExitChoice.ok || null:
        break;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider).value;
    if (session is! SignedIn) return const SizedBox.shrink();
    final theme = Theme.of(context);

    return PopupMenuButton<void>(
      tooltip: 'Conta',
      icon: const Icon(Icons.account_circle_outlined),
      itemBuilder: (context) => [
        PopupMenuItem<void>(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                session.name,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onSurface,
                ),
              ),
              Text(session.email, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<void>(
          onTap: () => context.push(
            session.isAdmin ? Routes.adminProfile : Routes.profile,
          ),
          child: const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.account_circle_outlined),
            title: Text('Meu perfil'),
          ),
        ),
        if (!session.isAdmin)
          PopupMenuItem<void>(
            onTap: () => context.push(Routes.settings),
            child: const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.settings_outlined),
              title: Text('Configurações'),
            ),
          ),
        PopupMenuItem<void>(
          onTap: () => _signOut(context, ref),
          child: const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.logout),
            title: Text('Sair'),
          ),
        ),
      ],
    );
  }
}

/// Aviso na Início quando o servidor invalidou a sessão.
class ReauthBanner extends ConsumerWidget {
  const ReauthBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider).value;
    if (session is! SignedIn || !session.needsReauth) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppCard(
        mergeSemantics: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Entre de novo', style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'A sessão no servidor expirou. Os pedidos continuam salvos '
              'neste aparelho, mas só serão enviados depois que você entrar '
              'de novo.',
              style: theme.textTheme.bodyMedium,
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: () => context.go(
                  session.isAdmin ? Routes.adminReauth : Routes.reauth,
                ),
                child: const Text('Entrar de novo'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _ExitChoice { ok, details, syncNow, discard }

/// Ainda há o que enviar: não deixa sair.
class _BlockedDialog extends StatelessWidget {
  const _BlockedDialog({
    required this.records,
    required this.permanent,
    required this.canSync,
  });

  final int records;
  final int permanent;
  final bool canSync;

  @override
  Widget build(BuildContext context) {
    final plural = records == 1;
    return AlertDialog(
      title: const Text('Ainda há dados não enviados'),
      content: Text(
        '${plural ? '1 registro ainda não foi enviado' : '$records registros ainda não foram enviados'}'
        ' ao servidor. Para não perder nada, só é possível sair depois '
        'que tudo for enviado.'
        '${permanent == 0 ? '' : ' $permanent com erro permanente precisam ser corrigidos em "Ver detalhes".'}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, _ExitChoice.details),
          child: const Text('Ver detalhes'),
        ),
        if (canSync)
          TextButton(
            onPressed: () => Navigator.pop(context, _ExitChoice.syncNow),
            child: const Text('Sincronizar agora'),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _ExitChoice.ok),
          child: const Text('Entendi'),
        ),
      ],
    );
  }
}

/// Só sobrou erro permanente: corrigir ou apagar tudo e sair.
class _DiscardDialog extends StatelessWidget {
  const _DiscardDialog(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('O servidor recusou dados deste aparelho'),
      content: Text(
        '${count == 1 ? '1 registro não pode' : '$count registros não podem'}'
        ' ser enviado, porque o servidor recusou os dados. O ideal é '
        'corrigir em "Ver detalhes". Se preferir sair agora, os dados deste '
        'aparelho serão apagados e o que não foi enviado será perdido.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, _ExitChoice.discard),
          child: const Text('Apagar e sair'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _ExitChoice.ok),
          child: const Text('Voltar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _ExitChoice.details),
          child: const Text('Ver detalhes'),
        ),
      ],
    );
  }
}
