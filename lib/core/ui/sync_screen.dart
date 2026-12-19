import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../sync/sync_overview.dart';
import '../theme/app_tokens.dart';
import 'app_card.dart';
import 'empty_state.dart';
import 'responsive.dart';
import 'section_header.dart';
import 'sync_card.dart';

/// Detalhes da sincronização: situação, botão e o erro de cada registro.
class SyncScreen extends ConsumerWidget {
  const SyncScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(syncOverviewProvider);
    final issues = ref.watch(syncIssuesProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Sincronização')),
      body: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            AppCard(
              mergeSemantics: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.xs,
                children: [
                  SyncChips(overview),
                  Text(
                    lastSyncText(overview),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: SyncNowButton(),
                  ),
                ],
              ),
            ),
            if (overview.downloadError != null) ...[
              const SectionHeader('Não foi possível baixar as novidades'),
              AppCard(
                child: Text(
                  'Vai tentar de novo sozinho quando houver internet. '
                  'Detalhe: ${overview.downloadError}',
                ),
              ),
            ],
            const SectionHeader('Registros com problema'),
            ...switch (issues) {
              AsyncData(:final value) when value.isEmpty => const [
                EmptyState(
                  icon: Icons.check_circle_outline,
                  title: 'Nenhum problema.',
                  message:
                      'Tudo o que foi feito neste aparelho está no '
                      'servidor ou vai ser enviado sozinho.',
                ),
              ],
              AsyncData(:final value) => [
                for (final issue in value)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: _IssueCard(issue),
                  ),
              ],
              AsyncError(:final error) => [Text('$error')],
              _ => const [LoadingView()],
            },
          ],
        ),
      ),
    );
  }
}

class _IssueCard extends StatelessWidget {
  const _IssueCard(this.issue);

  final SyncIssue issue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: () => context.push(issue.route),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.xxs,
        children: [
          Text(issue.title, style: theme.textTheme.titleSmall),
          Text(
            issue.status,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: issue.permanent
                  ? theme.colorScheme.error
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(issue.message, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
