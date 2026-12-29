import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_card.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/section_header.dart';
import '../../../core/ui/status_chip.dart';
import '../data/admin_gateway.dart';
import '../data/admin_providers.dart';
import '../domain/admin_models.dart';
import 'admin_page.dart';
import '../../profile/ui/avatar_photo.dart';

/// Equipe: vendedores (ativos primeiro) e administradoras. "Novo vendedor"
/// cria o usuário e o perfil pela função do servidor `create-seller`.
class TeamScreen extends ConsumerWidget {
  const TeamScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(teamProvider);
    return AdminPage(
      title: 'Equipe',
      actions: [
        IconButton(
          tooltip: 'Atualizar',
          icon: const Icon(Icons.refresh),
          onPressed: () => ref.invalidate(teamProvider),
        ),
      ],
      floatingAction: FloatingActionButton.extended(
        onPressed: () => _create(context, ref),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Novo vendedor'),
      ),
      body: AdminAsync(
        value: team,
        onRetry: () => ref.invalidate(teamProvider),
        data: (team) {
          final sellers = team.where((m) => m.isSeller).toList()
            ..sort((a, b) {
              if (a.active != b.active) return a.active ? -1 : 1;
              return a.name.compareTo(b.name);
            });
          final admins = team.where((m) => !m.isSeller).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.xl * 3,
            ),
            children: [
              const SectionHeader('Vendedores'),
              if (sellers.isEmpty)
                const EmptyState(
                  icon: Icons.badge_outlined,
                  title: 'Nenhum vendedor ainda',
                  message: 'Toque em "Novo vendedor" para cadastrar.',
                ),
              for (final m in sellers)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: MemberTile(
                    member: m,
                    onTap: () => context.push(Routes.adminSeller(m.id)),
                  ),
                ),
              const SectionHeader('Administração'),
              for (final m in admins)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: MemberTile(member: m),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final data =
        await showDialog<({String name, String email, String password})>(
          context: context,
          builder: (context) => const _NewSellerDialog(),
        );
    if (data == null || !context.mounted) return;
    final ok = await runAdminAction(
      context,
      () => ref
          .read(adminGatewayProvider)
          .createSeller(
            name: data.name,
            email: data.email,
            password: data.password,
          ),
      success:
          'Vendedor criado. Passe o e-mail e a senha para ${data.name} '
          'entrar no celular.',
    );
    if (ok) ref.invalidate(teamProvider);
  }
}

/// Pessoa da equipe: foto ou iniciais, nome, e-mail e situação.
class MemberTile extends StatelessWidget {
  const MemberTile({super.key, required this.member, this.onTap});

  final TeamMember member;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          AvatarPhoto(name: member.name, path: member.avatarPath),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.xxs,
              children: [
                Text(member.name, style: theme.textTheme.titleMedium),
                if (member.email case final email?)
                  Text(
                    email,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                if (!member.active)
                  const StatusChip(
                    label: 'Inativo',
                    tone: StatusTone.negative,
                    icon: Icons.block,
                  ),
              ],
            ),
          ),
          if (onTap != null)
            Icon(
              Icons.chevron_right,
              color: theme.colorScheme.onSurfaceVariant,
            ),
        ],
      ),
    );
  }
}

class _NewSellerDialog extends StatefulWidget {
  const _NewSellerDialog();

  @override
  State<_NewSellerDialog> createState() => _NewSellerDialogState();
}

class _NewSellerDialogState extends State<_NewSellerDialog> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _tried = false;
  bool _hidden = true;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Map<String, String> get _problems => {
    if (_name.text.trim().isEmpty) 'name': 'Informe o nome',
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim()))
      'email': 'E-mail inválido',
    if (_password.text.length < 8 || _password.text.length > 72)
      'password': 'De 8 a 72 caracteres',
  };

  @override
  Widget build(BuildContext context) {
    final problems = _tried ? _problems : const <String, String>{};
    void refresh(String _) => setState(() {});
    return AlertDialog(
      title: const Text('Novo vendedor'),
      scrollable: true,
      content: SizedBox(
        width: AppSizes.maxContentWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.sm,
          children: [
            TextField(
              controller: _name,
              onChanged: refresh,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Nome',
                errorText: problems['name'],
              ),
            ),
            TextField(
              controller: _email,
              onChanged: refresh,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: 'E-mail (para entrar no app)',
                errorText: problems['email'],
              ),
            ),
            TextField(
              controller: _password,
              onChanged: refresh,
              obscureText: _hidden,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: 'Senha inicial',
                errorText: problems['password'],
                helperText: 'Combine com o vendedor; ele usa para entrar.',
                suffixIcon: IconButton(
                  tooltip: _hidden ? 'Mostrar senha' : 'Esconder senha',
                  icon: Icon(
                    _hidden ? Icons.visibility_outlined : Icons.visibility_off,
                  ),
                  onPressed: () => setState(() => _hidden = !_hidden),
                ),
              ),
            ),
            Text(
              'Precisa de internet. A senha não fica guardada no app.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Voltar'),
        ),
        FilledButton(
          onPressed: () {
            setState(() => _tried = true);
            if (_problems.isNotEmpty) return;
            Navigator.pop(context, (
              name: _name.text.trim(),
              email: _email.text.trim().toLowerCase(),
              password: _password.text,
            ));
          },
          child: const Text('Criar vendedor'),
        ),
      ],
    );
  }
}
