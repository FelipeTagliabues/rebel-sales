import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/database/device_state.dart';
import '../../../core/routes.dart';
import '../../../core/sync/sync_runner.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/theme_mode.dart';
import '../../../core/ui/app_card.dart';
import '../../../core/ui/responsive.dart';
import '../../../core/ui/section_header.dart';

/// Envio automático ligado neste aparelho (padrão: ligado).
final autoSendProvider = StreamProvider<bool>(
  (ref) => ref.watch(databaseProvider).watchAutoSend(),
);

/// Configurações do aparelho do vendedor.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _setAutoSend(
    BuildContext context,
    WidgetRef ref,
    bool on,
  ) async {
    await ref.read(databaseProvider).setAutoSend(on);
    // Ao religar, manda já o que ficou na fila.
    if (on) unawaited(ref.read(syncRunnerProvider)?.runNow());
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final autoSend = ref.watch(autoSendProvider).value ?? true;
    final isLight = ref.watch(themeModeProvider) == ThemeMode.light;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Configurações')),
      body: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            const SectionHeader('Envio dos pedidos'),
            AppCard(
              mergeSemantics: false,
              padding: EdgeInsets.zero,
              child: SwitchListTile(
                value: autoSend,
                onChanged: (on) => _setAutoSend(context, ref, on),
                title: const Text('Envio automático'),
                subtitle: Text(
                  autoSend
                      ? 'Ligado: os pedidos sobem sozinhos quando há internet. '
                            'Recomendado, para nenhum pedido ficar só no '
                            'aparelho.'
                      : 'Desligado: os pedidos ficam guardados no aparelho e '
                            'só sobem quando você tocar em "Enviar pedidos '
                            'pendentes" na Início.',
                ),
              ),
            ),
            if (!autoSend)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  'Atenção: enquanto não forem enviados, os pedidos existem só '
                  'neste celular. Envie todo dia.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            const SectionHeader('Aparência'),
            AppCard(
              mergeSemantics: false,
              padding: EdgeInsets.zero,
              child: SwitchListTile(
                value: isLight,
                onChanged: (_) => ref.read(themeModeProvider.notifier).toggle(),
                title: const Text('Tema claro'),
                subtitle: const Text('O tema escuro é o padrão.'),
              ),
            ),
            const SectionHeader('Conta'),
            AppCard(
              onTap: () => context.push(Routes.profile),
              child: const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.account_circle_outlined),
                title: Text('Meu perfil'),
                subtitle: Text('Foto de perfil'),
                trailing: Icon(Icons.chevron_right),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
