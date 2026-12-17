import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/routes.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_card.dart';
import '../data/session_controller.dart';

/// Menu da conta na barra da Início: quem está dentro e "Sair".
class AccountMenuButton extends ConsumerWidget {
  const AccountMenuButton({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final pending = await ref.read(sessionProvider.notifier).signOut();
    if (pending == 0 || !context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ainda há dados não enviados'),
        content: Text(
          '${pending == 1 ? '1 alteração ainda não foi enviada' : '$pending alterações ainda não foram enviadas'}'
          ' ao servidor. Para não perder nada, só é possível sair depois '
          'que tudo for enviado.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Entendi'),
          ),
        ],
      ),
    );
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
                onPressed: () => context.go(Routes.reauth),
                child: const Text('Entrar de novo'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
