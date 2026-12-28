import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_card.dart';
import '../../../core/ui/buttons.dart';
import '../../../core/ui/confirm_dialog.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/responsive.dart';
import '../../../core/ui/search_field.dart';
import '../../clients/data/client_repository.dart';
import '../../clients/ui/client_card.dart';
import '../../orders/data/order_repository.dart';
import '../../orders/domain/order_stats.dart';
import '../data/route_repository.dart';
import '../domain/route_models.dart';

/// Rota do vendedor por dia da semana: checklist do dia, ajustes na ordem,
/// incluir e tirar clientes, passar para outro dia. Funciona sem internet;
/// o histórico das mudanças é gravado no servidor quando elas chegam.
class RouteScreen extends ConsumerStatefulWidget {
  const RouteScreen({super.key, this.now});

  /// Relógio, para os testes.
  final DateTime Function()? now;

  @override
  ConsumerState<RouteScreen> createState() => _RouteScreenState();
}

class _RouteScreenState extends ConsumerState<RouteScreen> {
  late int _weekday = _now().weekday;

  DateTime _now() => (widget.now ?? DateTime.now)();

  @override
  Widget build(BuildContext context) {
    final routesAsync = ref.watch(sellerRoutesProvider);
    final stops = ref.watch(sellerStopsProvider).value ?? const <RouteStop>[];
    final clients = {
      for (final c in ref.watch(clientsProvider).value ?? const <Client>[])
        c.id: c,
    };
    final orders = ref.watch(ordersProvider).value ?? const [];
    final now = _now();
    final isToday = _weekday == now.weekday;
    final served = isToday ? servedClientIds(orders, now) : const <String>{};

    return Scaffold(
      appBar: AppBar(title: const Text('Minha rota')),
      body: ContentWidth(
        child: switch (routesAsync) {
          AsyncValue(:final value?) => ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              _WeekdayPicker(
                selected: _weekday,
                today: now.weekday,
                onSelected: (day) => setState(() => _weekday = day),
              ),
              const SizedBox(height: AppSpacing.sm),
              ..._dayContent(value, stops, clients, served, isToday: isToday),
            ],
          ),
          AsyncValue(:final error?) => EmptyState.error(
            title: 'Não foi possível abrir a rota.',
            message: '$error',
          ),
          _ => const LoadingView(),
        },
      ),
    );
  }

  List<Widget> _dayContent(
    List<SalesRoute> routes,
    List<RouteStop> stops,
    Map<String, Client> clients,
    Set<String> served, {
    required bool isToday,
  }) {
    final dayRoutes = routes.where((r) => r.weekday == _weekday).toList();
    if (dayRoutes.isEmpty) {
      return [
        EmptyState(
          icon: Icons.route_outlined,
          title: 'Sem rota na ${weekdayName(_weekday).toLowerCase()}',
          message:
              'Crie a rota do dia com a cidade ou região e inclua os '
              'clientes na ordem da visita.',
          action: PrimaryButton(
            label: 'Criar rota',
            icon: Icons.add,
            expand: false,
            onPressed: () => _createRoute(),
          ),
        ),
      ];
    }
    return [
      for (final route in dayRoutes)
        _RouteSection(
          route: route,
          allRoutes: routes,
          stops: stops.where((s) => s.routeId == route.id).toList(),
          clients: clients,
          served: served,
          isToday: isToday,
        ),
    ];
  }

  Future<void> _createRoute() async {
    final name = await askText(
      context,
      title: 'Rota de ${weekdayName(_weekday).toLowerCase()}',
      label: 'Cidade ou região',
      action: 'Criar',
    );
    if (name == null || !mounted) return;
    await ref.read(routeRepositoryProvider).createRoute(_weekday, name);
  }
}

class _WeekdayPicker extends StatelessWidget {
  const _WeekdayPicker({
    required this.selected,
    required this.today,
    required this.onSelected,
  });

  final int selected;
  final int today;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        for (final MapEntry(key: day, value: name) in weekdayNames.entries)
          ChoiceChip(
            label: Text(
              day == today
                  ? '${name.substring(0, 3)} (hoje)'
                  : name.substring(0, 3),
            ),
            tooltip: name,
            selected: day == selected,
            onSelected: (_) => onSelected(day),
          ),
      ],
    );
  }
}

class _RouteSection extends ConsumerWidget {
  const _RouteSection({
    required this.route,
    required this.allRoutes,
    required this.stops,
    required this.clients,
    required this.served,
    required this.isToday,
  });

  final SalesRoute route;
  final List<SalesRoute> allRoutes;
  final List<RouteStop> stops;
  final Map<String, Client> clients;
  final Set<String> served;
  final bool isToday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final checklist = routeChecklist(stops, served);
    final coverage = routeCoverage(stops, served);
    final repo = ref.read(routeRepositoryProvider);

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
                    isToday
                        ? '${coverage.served} de ${coverage.total} '
                              '${coverage.total == 1 ? 'cliente atendido' : 'clientes atendidos'} hoje'
                        : '${coverage.total} '
                              '${coverage.total == 1 ? 'cliente' : 'clientes'}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Renomear rota',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                final name = await askText(
                  context,
                  title: 'Renomear rota',
                  label: 'Cidade ou região',
                  action: 'Salvar',
                  initial: route.name,
                );
                if (name != null) await repo.renameRoute(route.id, name);
              },
            ),
          ],
        ),
        if (isToday && coverage.total > 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: LinearProgressIndicator(
              value: coverage.served / coverage.total,
              semanticsLabel: 'Clientes atendidos',
            ),
          ),
        const SizedBox(height: AppSpacing.xs),
        if (checklist.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Text(
              'Nenhum cliente nesta rota ainda.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        for (final entry in checklist)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: _StopTile(
              entry: entry,
              client: clients[entry.stop.clientId],
              isToday: isToday,
              isFirst: entry.index == 1,
              isLast: entry.index == checklist.length,
              onAction: (action) => _onAction(context, ref, action, entry),
            ),
          ),
        SecondaryButton(
          label: 'Incluir cliente',
          icon: Icons.person_add_alt,
          onPressed: () async {
            final inRoute = stops.map((s) => s.clientId).toSet();
            final client = await pickClient(
              context,
              clients.values.where((c) => !inRoute.contains(c.id)).toList(),
            );
            if (client != null) await repo.addStop(route.id, client.id);
          },
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }

  Future<void> _onAction(
    BuildContext context,
    WidgetRef ref,
    _StopAction action,
    ChecklistEntry entry,
  ) async {
    final repo = ref.read(routeRepositoryProvider);
    final position = entry.index - 1;
    switch (action) {
      case _StopAction.sell:
        await context.push(Routes.newOrderFor(entry.stop.clientId));
      case _StopAction.up:
        await repo.moveStop(route.id, entry.stop.id, position - 1);
      case _StopAction.down:
        await repo.moveStop(route.id, entry.stop.id, position + 1);
      case _StopAction.otherDay:
        final others = allRoutes.where((r) => r.id != route.id).toList();
        if (others.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Crie antes a rota do outro dia.')),
          );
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
        if (target != null) await repo.moveToRoute(entry.stop.id, target.id);
      case _StopAction.remove:
        final name = clients[entry.stop.clientId]?.businessName ?? 'o cliente';
        final ok = await confirm(
          context,
          title: 'Tirar $name da rota?',
          message: 'O cliente continua cadastrado. Dá para incluir de novo.',
          action: 'Tirar',
        );
        if (ok) await repo.removeStop(entry.stop.id);
    }
  }
}

enum _StopAction { sell, up, down, otherDay, remove }

class _StopTile extends StatelessWidget {
  const _StopTile({
    required this.entry,
    required this.client,
    required this.isToday,
    required this.isFirst,
    required this.isLast,
    required this.onAction,
  });

  final ChecklistEntry entry;
  final Client? client;
  final bool isToday;
  final bool isFirst;
  final bool isLast;
  final ValueChanged<_StopAction> onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final client = this.client;
    final menu = PopupMenuButton<_StopAction>(
      tooltip: 'Opções da parada',
      onSelected: onAction,
      itemBuilder: (context) => [
        if (client != null)
          const PopupMenuItem(value: _StopAction.sell, child: Text('Vender')),
        if (!isFirst)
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

    final mark = isToday && entry.served
        ? Icon(
            Icons.check_circle,
            color: theme.colorScheme.primary,
            semanticLabel: 'Atendido hoje',
          )
        : Text('${entry.index}', style: theme.textTheme.titleMedium);

    if (client == null) {
      return AppCard(
        child: Row(
          spacing: AppSpacing.sm,
          children: [
            SizedBox(
              width: AppSizes.avatar,
              child: Center(child: mark),
            ),
            const Expanded(child: Text('Cliente ainda não baixado')),
            menu,
          ],
        ),
      );
    }
    return Row(
      spacing: AppSpacing.xs,
      children: [
        SizedBox(
          width: AppSpacing.lg,
          child: Center(child: mark),
        ),
        Expanded(
          child: ClientCard(
            businessName: client.businessName,
            ownerName: client.ownerName,
            city: client.city,
            protocol: client.protocol,
            status: client.status,
            highlighted: isToday && entry.served,
            onTap: () => onAction(_StopAction.sell),
            trailing: menu,
          ),
        ),
      ],
    );
  }
}

/// Pede um texto curto. Null se a pessoa desistir ou deixar vazio.
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String label,
  required String action,
  String initial = '',
}) async {
  final result = await showDialog<String>(
    context: context,
    builder: (context) => _TextDialog(
      title: title,
      label: label,
      action: action,
      initial: initial,
    ),
  );
  final trimmed = result?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

/// O diálogo é dono do controlador: ele só é descartado quando o diálogo
/// sai da tela, depois da animação de fechar.
class _TextDialog extends StatefulWidget {
  const _TextDialog({
    required this.title,
    required this.label,
    required this.action,
    required this.initial,
  });

  final String title;
  final String label;
  final String action;
  final String initial;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: widget.label),
        onSubmitted: (value) => Navigator.pop(context, value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Voltar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(widget.action),
        ),
      ],
    );
  }
}

/// Escolhe um cliente da lista, com busca por nome, titular ou cidade.
Future<Client?> pickClient(BuildContext context, List<Client> clients) {
  return showModalBottomSheet<Client>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _ClientPicker(clients: clients),
  );
}

class _ClientPicker extends StatefulWidget {
  const _ClientPicker({required this.clients});

  final List<Client> clients;

  @override
  State<_ClientPicker> createState() => _ClientPickerState();
}

class _ClientPickerState extends State<_ClientPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final shown =
        widget.clients
            .where(
              (c) =>
                  q.isEmpty ||
                  c.businessName.toLowerCase().contains(q) ||
                  c.ownerName.toLowerCase().contains(q) ||
                  c.city.toLowerCase().contains(q),
            )
            .toList()
          ..sort((a, b) => a.businessName.compareTo(b.businessName));
    return FractionallySizedBox(
      heightFactor: 0.85,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: Column(
          children: [
            SearchField(
              hint: 'Buscar cliente',
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: shown.isEmpty
                  ? const EmptyState(
                      icon: Icons.person_search,
                      title: 'Nenhum cliente para incluir',
                    )
                  : ListView.separated(
                      itemCount: shown.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.xs),
                      itemBuilder: (context, i) => ClientCard(
                        businessName: shown[i].businessName,
                        ownerName: shown[i].ownerName,
                        city: shown[i].city,
                        protocol: shown[i].protocol,
                        status: shown[i].status,
                        onTap: () => Navigator.pop(context, shown[i]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
