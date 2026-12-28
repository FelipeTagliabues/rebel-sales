import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../core/router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/confirm_dialog.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/section_header.dart';
import '../../../core/ui/text_prompt.dart';
import '../../profile/ui/avatar_photo.dart';
import '../data/admin_gateway.dart';
import '../data/admin_providers.dart';
import '../domain/admin_models.dart';
import '../domain/goals.dart';
import 'admin_page.dart';

/// Um vendedor: nome, ativo/inativo e metas (diária e semanal de clientes
/// atendidos; de vendas em reais, opcional).
class SellerScreen extends ConsumerWidget {
  const SellerScreen({super.key, required this.sellerId});

  final String sellerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(teamProvider);
    final goals = ref.watch(adminGoalsProvider);
    void retry() => ref
      ..invalidate(teamProvider)
      ..invalidate(adminGoalsProvider);
    return AdminPage(
      title: 'Vendedor',
      body: AdminAsync(
        value: team,
        onRetry: retry,
        data: (team) => AdminAsync(
          value: goals,
          onRetry: retry,
          data: (goals) {
            final seller = team.where((m) => m.id == sellerId).firstOrNull;
            if (seller == null || !seller.isSeller) {
              return const EmptyState(
                icon: Icons.person_off_outlined,
                title: 'Vendedor não encontrado',
              );
            }
            return _Body(
              seller: seller,
              goal: goals.where((g) => g.sellerId == sellerId).firstOrNull,
            );
          },
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.seller, required this.goal});

  final TeamMember seller;
  final SellerGoal? goal;

  Future<void> _update(
    BuildContext context,
    WidgetRef ref, {
    String? name,
    bool? active,
    required String success,
  }) async {
    final ok = await runAdminAction(
      context,
      () => ref
          .read(adminGatewayProvider)
          .updateSeller(
            seller.id,
            name: name ?? seller.name,
            active: active ?? seller.active,
          ),
      success: success,
    );
    if (ok) ref.invalidate(teamProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Row(
          spacing: AppSpacing.md,
          children: [
            AvatarPhoto(
              name: seller.name,
              path: seller.avatarPath,
              size: AppSizes.avatarLarge,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(seller.name, style: theme.textTheme.headlineSmall),
                  if (seller.email case final email?) Text(email, style: muted),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Renomear',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                final name = await askText(
                  context,
                  title: 'Nome do vendedor',
                  label: 'Nome',
                  action: 'Salvar',
                  initial: seller.name,
                );
                if (name == null || !context.mounted) return;
                await _update(context, ref, name: name, success: 'Nome salvo.');
              },
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Ativo'),
          subtitle: Text(
            seller.active
                ? 'Pode entrar no app e enviar pedidos.'
                : 'Não entra nem envia. Os pedidos dele continuam guardados.',
          ),
          value: seller.active,
          onChanged: (on) async {
            if (!on) {
              final ok = await confirm(
                context,
                title: 'Desativar ${seller.name}?',
                message:
                    'Ele não consegue mais entrar nem enviar pedidos. O que '
                    'ainda estiver só no celular dele fica lá até você '
                    'reativar. Nada é apagado.',
                action: 'Desativar',
              );
              if (!ok || !context.mounted) return;
            }
            await _update(
              context,
              ref,
              active: on,
              success: on ? 'Vendedor reativado.' : 'Vendedor desativado.',
            );
          },
        ),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            OutlinedButton.icon(
              onPressed: () =>
                  context.push(Routes.adminOrdersFor(sellerId: seller.id)),
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('Pedidos'),
            ),
            OutlinedButton.icon(
              onPressed: () => context.push(Routes.adminRoutesFor(seller.id)),
              icon: const Icon(Icons.route_outlined),
              label: const Text('Rotas'),
            ),
          ],
        ),
        const SectionHeader('Metas'),
        Text(
          'A principal é a de clientes atendidos (com pedido não cancelado no '
          'dia). A de vendas é opcional. Deixe vazio para não ter meta.',
          style: muted,
        ),
        const SizedBox(height: AppSpacing.sm),
        _GoalForm(sellerId: seller.id, goal: goal),
      ],
    );
  }
}

class _GoalForm extends ConsumerStatefulWidget {
  const _GoalForm({required this.sellerId, required this.goal});

  final String sellerId;
  final SellerGoal? goal;

  @override
  ConsumerState<_GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends ConsumerState<_GoalForm> {
  late final _dailyClients = _count(widget.goal?.dailyClients);
  late final _weeklyClients = _count(widget.goal?.weeklyClients);
  late final _dailySales = _money(widget.goal?.dailySalesCents);
  late final _weeklySales = _money(widget.goal?.weeklySalesCents);
  Map<String, String> _problems = const {};
  bool _saving = false;

  TextEditingController _count(int? v) =>
      TextEditingController(text: v == null ? '' : '$v');
  TextEditingController _money(int? v) =>
      TextEditingController(text: v == null ? '' : centsToText(v));

  @override
  void dispose() {
    for (final c in [
      _dailyClients,
      _weeklyClients,
      _dailySales,
      _weeklySales,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final result = goalFromForm(
      sellerId: widget.sellerId,
      current: widget.goal,
      dailyClients: _dailyClients.text,
      weeklyClients: _weeklyClients.text,
      dailySales: _dailySales.text,
      weeklySales: _weeklySales.text,
    );
    setState(() => _problems = result.problems);
    final goal = result.goal;
    if (goal == null) return;
    setState(() => _saving = true);
    final ok = await runAdminAction(
      context,
      () => ref.read(adminGatewayProvider).saveGoal(goal),
      success: 'Metas salvas.',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) ref.invalidate(adminGoalsProvider);
  }

  Widget _field(
    TextEditingController controller,
    String label,
    String key, {
    bool money = false,
  }) => SizedBox(
    width: 220,
    child: TextField(
      controller: controller,
      keyboardType: money
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.number,
      inputFormatters: [
        money
            ? FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))
            : FilteringTextInputFormatter.digitsOnly,
      ],
      decoration: InputDecoration(
        labelText: label,
        prefixText: money ? 'R\$ ' : null,
        errorText: _problems[key],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.sm,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            _field(_dailyClients, 'Clientes atendidos por dia', 'dailyClients'),
            _field(
              _weeklyClients,
              'Clientes atendidos por semana',
              'weeklyClients',
            ),
            _field(_dailySales, 'Vendas por dia', 'dailySales', money: true),
            _field(
              _weeklySales,
              'Vendas por semana',
              'weeklySales',
              money: true,
            ),
          ],
        ),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: const Icon(Icons.flag_outlined),
          label: const Text('Salvar metas'),
        ),
      ],
    );
  }
}
