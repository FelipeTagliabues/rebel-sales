import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../core/router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_card.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/section_header.dart';
import '../../../core/ui/status_chip.dart';
import '../../profile/ui/avatar_photo.dart';
import '../data/admin_providers.dart';
import '../domain/admin_models.dart';
import '../domain/dashboard.dart';
import 'admin_page.dart';
import 'admin_pickers.dart';
import 'bar_chart.dart';

const _months = [
  'jan', 'fev', 'mar', 'abr', 'mai', 'jun', //
  'jul', 'ago', 'set', 'out', 'nov', 'dez',
];

/// Painel: clientes atendidos (o principal) e vendas, hoje e na semana, com
/// as metas; por vendedor e da equipe; evolução por dia e por mês. Só dados
/// reais do servidor.
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key, this.now});

  final DateTime Function()? now;

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

enum _Measure { clients, sales }

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  String? _sellerId;
  _Measure _measure = _Measure.clients;
  late final DateTime _from = dashboardFrom(_now());

  DateTime _now() => (widget.now ?? DateTime.now)();

  void _reload() => ref
    ..invalidate(teamProvider)
    ..invalidate(dashboardProvider(_from));

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(dashboardProvider(_from));
    return AdminPage(
      title: 'Painel',
      actions: [
        IconButton(
          tooltip: 'Atualizar',
          icon: const Icon(Icons.refresh),
          onPressed: _reload,
        ),
      ],
      body: AdminAsync(value: data, onRetry: _reload, data: _content),
    );
  }

  Widget _content(DashboardData data) {
    final now = _now();
    if (data.sellers.isEmpty) {
      return EmptyState(
        icon: Icons.badge_outlined,
        title: 'Nenhum vendedor ainda',
        message:
            'Cadastre um vendedor em Equipe. O painel mostra os pedidos '
            'reais assim que eles chegarem.',
        action: OutlinedButton(
          onPressed: () => context.go(Routes.adminTeam),
          child: const Text('Abrir Equipe'),
        ),
      );
    }
    final active = data.sellers.where((s) => s.active).toList();
    Performance perf(TeamMember s) => sellerPerformance(
      s.id,
      data.orders,
      now,
      goal: data.goals.where((g) => g.sellerId == s.id).firstOrNull,
      routes: data.routes,
      stops: data.stops,
    );
    final selected = data.sellers.where((s) => s.id == _sellerId).firstOrNull;
    final perfs = {for (final s in active) s.id: perf(s)};
    final shown = selected == null
        ? combine(perfs.values)
        : perfs[selected.id] ?? perf(selected);
    final daily = dailySeries(data.orders, now, sellerId: _sellerId);
    final monthly = monthlySeries(data.orders, now, sellerId: _sellerId);
    final noOrders = data.orders.isEmpty;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        ChipRow(
          children: [
            SellerFilter(
              sellers: data.sellers,
              selected: _sellerId,
              onChanged: (id) => setState(() => _sellerId = id),
            ),
          ],
        ),
        SectionHeader(
          selected == null
              ? 'Hoje, equipe toda (${formatDate(now)})'
              : 'Hoje, ${selected.name} (${formatDate(now)})',
        ),
        _Tiles(perf: shown),
        if (selected == null && active.isNotEmpty) ...[
          const SectionHeader('Por vendedor'),
          for (final s in active)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: _SellerCard(
                seller: s,
                perf: perfs[s.id]!,
                onTap: () => setState(() => _sellerId = s.id),
              ),
            ),
        ],
        SectionHeader(
          'Evolução',
          trailing: SegmentedButton<_Measure>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: _Measure.clients, label: Text('Clientes')),
              ButtonSegment(value: _Measure.sales, label: Text('Vendas')),
            ],
            selected: {_measure},
            onSelectionChanged: (s) => setState(() => _measure = s.single),
          ),
        ),
        if (noOrders)
          const EmptyState(
            icon: Icons.insights_outlined,
            title: 'Ainda não há pedidos',
            message:
                'Os gráficos aparecem quando os vendedores enviarem os '
                'primeiros pedidos.',
          )
        else
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: [
              _ChartCard(
                title: _measure == _Measure.clients
                    ? 'Clientes atendidos por dia (30 dias)'
                    : 'Vendas por dia (30 dias)',
                child: BarChart(
                  points: [for (final b in daily) _point(b, daily: true)],
                  semanticLabel: 'Gráfico por dia, últimos 30 dias',
                  formatValue: _format,
                  labelEvery: 7,
                ),
              ),
              _ChartCard(
                title: _measure == _Measure.clients
                    ? 'Clientes atendidos por mês (12 meses)'
                    : 'Vendas por mês (12 meses)',
                child: BarChart(
                  points: [for (final b in monthly) _point(b, daily: false)],
                  semanticLabel: 'Gráfico por mês, últimos 12 meses',
                  formatValue: _format,
                  labelEvery: 2,
                ),
              ),
            ],
          ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Cliente atendido = cliente com pedido não cancelado no dia. Na '
          'semana (de segunda a hoje) e no mês, somam-se os dias.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }

  String _format(int value) =>
      _measure == _Measure.clients ? '$value' : formatCents(value);

  BarPoint _point(Bucket b, {required bool daily}) {
    final value = _measure == _Measure.clients ? b.clients : b.cents;
    final label = daily ? '${b.start.day}' : _months[b.start.month - 1];
    final when = daily
        ? formatDate(b.start)
        : '${_months[b.start.month - 1]}/${b.start.year}';
    return (
      label: label,
      tooltip:
          '$when: ${_format(value)} · ${b.orders} '
          '${b.orders == 1 ? 'pedido' : 'pedidos'}',
      value: value,
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Dois lado a lado no computador; um embaixo do outro no celular.
        final width = constraints.maxWidth >= 840
            ? (constraints.maxWidth - AppSpacing.md) / 2
            : constraints.maxWidth;
        return SizedBox(
          width: width,
          child: AppCard(
            // O gráfico tem partes que recebem foco ("Ver em tabela").
            mergeSemantics: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.sm,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                child,
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Números de hoje e da semana. Clientes em destaque; vendas em segundo.
class _Tiles extends StatelessWidget {
  const _Tiles({required this.perf});

  final Performance perf;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // 2 por linha no celular, 3 no tablet, 5 no computador.
        final w = constraints.maxWidth;
        final columns = w >= 900 ? 5 : (w >= 560 ? 3 : 2);
        final width = (w - AppSpacing.sm * (columns - 1)) / columns;
        return _wrap(width);
      },
    );
  }

  Widget _wrap(double width) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        _GoalTile(
          width: width,
          title: 'Clientes atendidos hoje',
          value: '${perf.todayClients}',
          done: perf.todayClients,
          goal: perf.dailyClientsGoal,
          goalText: perf.dailyClientsGoal == null
              ? null
              : 'meta ${perf.dailyClientsGoal}',
          primary: true,
        ),
        _GoalTile(
          width: width,
          title: 'Clientes atendidos na semana',
          value: '${perf.weekClients}',
          done: perf.weekClients,
          goal: perf.weeklyClientsGoal,
          goalText: perf.weeklyClientsGoal == null
              ? null
              : 'meta ${perf.weeklyClientsGoal}',
          primary: true,
        ),
        _GoalTile(
          width: width,
          title: 'Rota de hoje',
          value: perf.routeTotal == 0
              ? 'sem rota'
              : '${perf.routeServed} de ${perf.routeTotal}',
          done: perf.routeServed,
          goal: perf.routeTotal == 0 ? null : perf.routeTotal,
          goalText: perf.routeNames.isEmpty ? null : perf.routeNames.join(', '),
        ),
        _GoalTile(
          width: width,
          title: 'Vendas hoje',
          value: formatCents(perf.todayCents),
          done: perf.todayCents,
          goal: perf.dailySalesGoal,
          goalText: perf.dailySalesGoal == null
              ? '${perf.todayOrders} '
                    '${perf.todayOrders == 1 ? 'pedido' : 'pedidos'}'
              : 'meta ${formatCents(perf.dailySalesGoal!)}',
        ),
        _GoalTile(
          width: width,
          title: 'Vendas na semana',
          value: formatCents(perf.weekCents),
          done: perf.weekCents,
          goal: perf.weeklySalesGoal,
          goalText: perf.weeklySalesGoal == null
              ? null
              : 'meta ${formatCents(perf.weeklySalesGoal!)}',
        ),
      ],
    );
  }
}

class _GoalTile extends StatelessWidget {
  const _GoalTile({
    required this.title,
    required this.value,
    required this.done,
    required this.goal,
    this.goalText,
    this.primary = false,
    this.width = 200,
  });

  final String title;
  final String value;
  final int done;
  final int? goal;
  final String? goalText;
  final bool primary;
  final double width;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = progress(done, goal);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return SizedBox(
      width: width,
      child: AppCard(
        highlighted: primary,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.xxs,
          children: [
            Text(title, style: muted),
            Text(
              value,
              style: primary
                  ? theme.textTheme.headlineMedium
                  : theme.textTheme.titleLarge,
            ),
            if (p != null) ...[
              LinearProgressIndicator(
                value: p.clamp(0, 1).toDouble(),
                semanticsLabel: title,
                semanticsValue: '${(p * 100).round()}%',
              ),
              if (p >= 1)
                const StatusChip(
                  label: 'Meta batida',
                  tone: StatusTone.positive,
                  icon: Icons.check_circle_outline,
                )
              else
                Text('${(p * 100).round()}% · $goalText', style: muted),
            ] else if (goalText != null)
              Text(goalText!, style: muted)
            else
              Text('sem meta', style: muted),
          ],
        ),
      ),
    );
  }
}

class _SellerCard extends StatelessWidget {
  const _SellerCard({
    required this.seller,
    required this.perf,
    required this.onTap,
  });

  final TeamMember seller;
  final Performance perf;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final day = progress(perf.todayClients, perf.dailyClientsGoal);
    final week = progress(perf.weekClients, perf.weeklyClientsGoal);
    String pct(double? p) => p == null ? '' : ' (${(p * 100).round()}%)';
    return AppCard(
      onTap: onTap,
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          AvatarPhoto(name: seller.name, path: seller.avatarPath),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.xxs,
              children: [
                Text(seller.name, style: theme.textTheme.titleMedium),
                Text(
                  'Hoje: ${perf.todayClients}'
                  '${perf.dailyClientsGoal == null ? '' : ' de ${perf.dailyClientsGoal}'}'
                  ' ${perf.todayClients == 1 && perf.dailyClientsGoal == null ? 'cliente' : 'clientes'}'
                  '${pct(day)} · Semana: ${perf.weekClients}'
                  '${perf.weeklyClientsGoal == null ? '' : ' de ${perf.weeklyClientsGoal}'}'
                  '${pct(week)}',
                  style: theme.textTheme.bodyMedium,
                ),
                if (day != null)
                  LinearProgressIndicator(
                    value: day.clamp(0, 1).toDouble(),
                    semanticsLabel: 'Meta do dia de ${seller.name}',
                    semanticsValue: '${(day * 100).round()}%',
                  ),
                Text(
                  [
                    if (perf.routeTotal > 0)
                      'Rota ${perf.routeNames.join(', ')}: '
                          '${perf.routeServed} de ${perf.routeTotal}',
                    'Vendas hoje ${formatCents(perf.todayCents)}',
                  ].join(' · '),
                  style: muted,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
