import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_card.dart';
import '../../../core/ui/confirm_dialog.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/text_prompt.dart';
import '../../clients/ui/client_card.dart';
import '../../routes/domain/route_models.dart';
import '../data/admin_gateway.dart';
import '../data/admin_providers.dart';
import '../domain/admin_models.dart';
import '../domain/route_admin.dart';
import 'admin_page.dart';
import 'admin_pickers.dart';

/// Rotas de cada vendedor por dia da semana, e o histórico das mudanças
/// (feitas por ela ou pelo vendedor). Online: grava direto no servidor; o
/// aparelho do vendedor recebe na próxima sincronização.
class AdminRoutesScreen extends ConsumerStatefulWidget {
  const AdminRoutesScreen({super.key, this.sellerId, this.now});

  final String? sellerId;
  final DateTime Function()? now;

  @override
  ConsumerState<AdminRoutesScreen> createState() => _AdminRoutesScreenState();
}

enum _View { routes, history }

class _AdminRoutesScreenState extends ConsumerState<AdminRoutesScreen> {
  late String? _sellerId = widget.sellerId;
  late int _weekday = _now().weekday;
  _View _view = _View.routes;

  DateTime _now() => (widget.now ?? DateTime.now)();

  @override
  Widget build(BuildContext context) {
    final sellers = ref.watch(sellersProvider);
    return AdminPage(
      title: 'Rotas',
      actions: [
        if (_sellerId != null)
          IconButton(
            tooltip: 'Atualizar',
            icon: const Icon(Icons.refresh),
            onPressed: () => _reload(_sellerId!),
          ),
      ],
      body: AdminAsync(
        value: sellers,
        onRetry: () => ref.invalidate(teamProvider),
        data: (sellers) {
          if (sellers.isEmpty) {
            return const EmptyState(
              icon: Icons.badge_outlined,
              title: 'Nenhum vendedor',
              message: 'Cadastre um vendedor em Equipe para montar rotas.',
            );
          }
          final sellerId =
              _sellerId ??
              (sellers.where((s) => s.active).firstOrNull ?? sellers.first).id;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  0,
                ),
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SellerFilter(
                      sellers: sellers,
                      selected: sellerId,
                      allowAll: false,
                      onChanged: (id) => setState(() => _sellerId = id),
                    ),
                    SegmentedButton<_View>(
                      segments: const [
                        ButtonSegment(
                          value: _View.routes,
                          label: Text('Rotas'),
                          icon: Icon(Icons.route_outlined),
                        ),
                        ButtonSegment(
                          value: _View.history,
                          label: Text('Histórico'),
                          icon: Icon(Icons.history),
                        ),
                      ],
                      selected: {_view},
                      onSelectionChanged: (s) =>
                          setState(() => _view = s.single),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _view == _View.routes
                    ? _routes(sellerId)
                    : _History(sellerId: sellerId),
              ),
            ],
          );
        },
      ),
    );
  }

  void _reload(String sellerId) => ref
    ..invalidate(adminRoutesProvider(sellerId))
    ..invalidate(adminRouteStopsProvider(sellerId))
    ..invalidate(adminRouteChangesProvider(sellerId))
    ..invalidate(adminClientsProvider);

  Widget _routes(String sellerId) {
    final routes = ref.watch(adminRoutesProvider(sellerId));
    final stops = ref.watch(adminRouteStopsProvider(sellerId));
    return AdminAsync(
      value: routes,
      onRetry: () => _reload(sellerId),
      data: (routes) => AdminAsync(
        value: stops,
        onRetry: () => _reload(sellerId),
        data: (stops) {
          final clients = <String, AdminClient>{
            for (final c in ref.watch(adminClientsProvider).value ?? const [])
              c.id: c,
          };
          final dayRoutes = routes.where((r) => r.weekday == _weekday).toList()
            ..sort((a, b) => compareNames(a.name, b.name));
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              ChipRow(
                children: [
                  for (final MapEntry(key: day, value: name)
                      in weekdayNames.entries)
                    ChoiceChip(
                      label: Text(_dayLabel(day, name, routes)),
                      selected: day == _weekday,
                      onSelected: (_) => setState(() => _weekday = day),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              if (dayRoutes.isEmpty)
                EmptyState(
                  icon: Icons.route_outlined,
                  title: 'Sem rota na ${weekdayName(_weekday).toLowerCase()}',
                  message:
                      'Uma rota por dia: a cidade ou região, com os '
                      'clientes na ordem da visita.',
                  action: FilledButton.icon(
                    onPressed: () => _createRoute(sellerId),
                    icon: const Icon(Icons.add),
                    label: const Text('Criar rota'),
                  ),
                ),
              for (final route in dayRoutes)
                _RouteEditor(
                  route: route,
                  allRoutes: routes,
                  stops: stops,
                  clients: clients,
                  onChanged: () => _reload(sellerId),
                ),
            ],
          );
        },
      ),
    );
  }

  String _dayLabel(int day, String name, List<SalesRoute> routes) {
    final short = name.substring(0, 3);
    final names = routes.where((r) => r.weekday == day).map((r) => r.name);
    return names.isEmpty ? short : '$short · ${names.join(', ')}';
  }

  Future<void> _createRoute(String sellerId) async {
    final name = await askText(
      context,
      title: 'Rota de ${weekdayName(_weekday).toLowerCase()}',
      label: 'Cidade ou região',
      action: 'Criar',
    );
    if (name == null || !mounted) return;
    final ok = await runAdminAction(
      context,
      () => ref
          .read(adminGatewayProvider)
          .saveRoute(
            SalesRoute(
              id: const Uuid().v4(),
              sellerId: sellerId,
              weekday: _weekday,
              name: name,
            ),
          ),
      success: 'Rota criada.',
    );
    if (ok) _reload(sellerId);
  }
}

class _RouteEditor extends ConsumerWidget {
  const _RouteEditor({
    required this.route,
    required this.allRoutes,
    required this.stops,
    required this.clients,
    required this.onChanged,
  });

  final SalesRoute route;
  final List<SalesRoute> allRoutes;
  final List<RouteStop> stops;
  final Map<String, AdminClient> clients;
  final VoidCallback onChanged;

  List<RouteStop> get _ordered =>
      orderedStops(stops.where((s) => s.routeId == route.id));

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    List<RouteStop> changes, {
    String? success,
  }) async {
    if (changes.isEmpty) return;
    final ok = await runAdminAction(
      context,
      () => ref.read(adminGatewayProvider).saveStops(changes),
      success: success,
    );
    if (ok) onChanged();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ordered = _ordered;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(route.name, style: theme.textTheme.titleLarge),
                  Text(
                    '${weekdayName(route.weekday)} · ${ordered.length} '
                    '${ordered.length == 1 ? 'cliente' : 'clientes'}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Opções da rota ${route.name}',
              onSelected: (action) => action == 'rename'
                  ? _rename(context, ref)
                  : _remove(context, ref),
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'rename', child: Text('Renomear')),
                PopupMenuItem(value: 'remove', child: Text('Excluir rota')),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        if (ordered.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              'Nenhum cliente nesta rota ainda.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        for (final (index, stop) in ordered.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: _StopRow(
              index: index,
              client: clients[stop.clientId],
              isLast: index == ordered.length - 1,
              onAction: (action) =>
                  _stopAction(context, ref, action, stop, index),
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => _addClient(context, ref),
            icon: const Icon(Icons.person_add_alt),
            label: const Text('Incluir cliente'),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }

  Future<void> _addClient(BuildContext context, WidgetRef ref) async {
    final inRoute = _ordered.map((s) => s.clientId).toSet();
    final options = clients.values
        .where(
          (c) =>
              c.sellerId == route.sellerId &&
              !inRoute.contains(c.id) &&
              (c.status == ClientStatus.approved ||
                  c.status == ClientStatus.pending),
        )
        .toList();
    final client = await pickAdminClient(
      context,
      options,
      title: 'Incluir na rota ${route.name}',
    );
    if (client == null || !context.mounted) return;
    await _save(
      context,
      ref,
      addStopChanges(route, _ordered, client.id),
      success: '${client.businessName} incluído.',
    );
  }

  Future<void> _stopAction(
    BuildContext context,
    WidgetRef ref,
    _StopAction action,
    RouteStop stop,
    int index,
  ) async {
    final now = DateTime.now().toUtc();
    switch (action) {
      case _StopAction.up || _StopAction.down:
        await _save(
          context,
          ref,
          moveStop(
            _ordered,
            stop.id,
            index + (action == _StopAction.up ? -1 : 1),
          ),
        );
      case _StopAction.remove:
        await _save(context, ref, [
          stop.copyWith(deletedAt: now),
        ], success: 'Cliente tirado da rota.');
      case _StopAction.otherDay:
        final others = allRoutes.where((r) => r.id != route.id).toList()
          ..sort((a, b) => a.weekday.compareTo(b.weekday));
        if (others.isEmpty) {
          showAdminMessage(context, 'Crie antes a rota do outro dia.');
          return;
        }
        final target = await showDialog<SalesRoute>(
          context: context,
          builder: (context) => SimpleDialog(
            title: const Text('Passar para a rota de'),
            children: [
              for (final r in others)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, r),
                  child: Text('${weekdayName(r.weekday)} · ${r.name}'),
                ),
            ],
          ),
        );
        if (target == null || !context.mounted) return;
        await _save(
          context,
          ref,
          moveToRouteChanges(
            stop,
            stops.where((s) => s.routeId == target.id).toList(),
            target.id,
            now,
          ),
          success: 'Cliente passado para ${weekdayName(target.weekday)}.',
        );
    }
  }

  Future<void> _rename(BuildContext context, WidgetRef ref) async {
    final name = await askText(
      context,
      title: 'Renomear rota',
      label: 'Cidade ou região',
      action: 'Salvar',
      initial: route.name,
    );
    if (name == null || !context.mounted) return;
    final ok = await runAdminAction(
      context,
      () => ref
          .read(adminGatewayProvider)
          .saveRoute(
            SalesRoute(
              id: route.id,
              sellerId: route.sellerId,
              weekday: route.weekday,
              name: name,
            ),
          ),
      success: 'Rota renomeada.',
    );
    if (ok) onChanged();
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final ok = await confirm(
      context,
      title: 'Excluir a rota ${route.name}?',
      message:
          'Os clientes saem da rota (continuam cadastrados) e a mudança '
          'fica no histórico.',
      action: 'Excluir',
    );
    if (!ok || !context.mounted) return;
    final changes = removeRouteChanges(route, _ordered, DateTime.now().toUtc());
    final gateway = ref.read(adminGatewayProvider);
    final done = await runAdminAction(context, () async {
      await gateway.saveStops(changes.stops);
      await gateway.saveRoute(changes.route);
    }, success: 'Rota excluída.');
    if (done) onChanged();
  }
}

enum _StopAction { up, down, otherDay, remove }

class _StopRow extends StatelessWidget {
  const _StopRow({
    required this.index,
    required this.client,
    required this.isLast,
    required this.onAction,
  });

  final int index;
  final AdminClient? client;
  final bool isLast;
  final ValueChanged<_StopAction> onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final client = this.client;
    final menu = PopupMenuButton<_StopAction>(
      tooltip: 'Opções da parada ${index + 1}',
      onSelected: onAction,
      itemBuilder: (context) => [
        if (index > 0)
          const PopupMenuItem(value: _StopAction.up, child: Text('Subir')),
        if (!isLast)
          const PopupMenuItem(value: _StopAction.down, child: Text('Descer')),
        const PopupMenuItem(
          value: _StopAction.otherDay,
          child: Text('Passar para outro dia'),
        ),
        const PopupMenuItem(
          value: _StopAction.remove,
          child: Text('Tirar da rota'),
        ),
      ],
    );
    return Row(
      spacing: AppSpacing.xs,
      children: [
        SizedBox(
          width: AppSpacing.lg,
          child: Text(
            '${index + 1}',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
        ),
        Expanded(
          child: client == null
              ? AppCard(
                  child: Row(
                    children: [
                      const Expanded(child: Text('Cliente não encontrado')),
                      menu,
                    ],
                  ),
                )
              : ClientCard(
                  businessName: client.businessName,
                  ownerName: client.ownerName,
                  city: client.city,
                  protocol: client.protocol,
                  status: client.status.name,
                  trailing: menu,
                ),
        ),
      ],
    );
  }
}

/// Histórico das rotas do vendedor: quem mudou, o quê e quando.
class _History extends ConsumerWidget {
  const _History({required this.sellerId});

  final String sellerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final changes = ref.watch(adminRouteChangesProvider(sellerId));
    final routes = <String, SalesRoute>{
      for (final r
          in ref.watch(adminRoutesProvider(sellerId)).value ?? const [])
        r.id: r,
    };
    final clients = <String, String>{
      for (final c in ref.watch(adminClientsProvider).value ?? const [])
        c.id: c.businessName,
    };
    final names = ref.watch(memberNamesProvider).value ?? const {};
    final theme = Theme.of(context);
    return AdminAsync(
      value: changes,
      onRetry: () => ref.invalidate(adminRouteChangesProvider(sellerId)),
      data: (changes) {
        if (changes.isEmpty) {
          return const EmptyState(
            icon: Icons.history,
            title: 'Nenhuma mudança ainda',
            message: 'As mudanças nas rotas deste vendedor aparecem aqui.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.md),
          itemCount: changes.length,
          separatorBuilder: (_, _) => const Divider(height: AppSpacing.md),
          itemBuilder: (context, i) {
            final change = changes[i];
            final route = routes[change.routeId];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  change.describe(clientName: clients[change.clientId]),
                  style: theme.textTheme.bodyLarge,
                ),
                Text(
                  [
                    formatDateTime(change.changedAt),
                    route == null
                        ? 'rota excluída'
                        : '${weekdayName(route.weekday)} · ${route.name}',
                    'por ${names[change.actorId] ?? 'alguém'}',
                  ].join(' · '),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
