import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/search_field.dart';
import '../../clients/ui/client_card.dart';
import '../domain/admin_models.dart';

/// Escolha de vendedor para filtrar: "Todos os vendedores" ou um deles.
class SellerFilter extends StatelessWidget {
  const SellerFilter({
    super.key,
    required this.sellers,
    required this.selected,
    required this.onChanged,
    this.allowAll = true,
  });

  final List<TeamMember> sellers;
  final String? selected;
  final ValueChanged<String?> onChanged;
  final bool allowAll;

  @override
  Widget build(BuildContext context) {
    final current = sellers.where((s) => s.id == selected).firstOrNull;
    return MenuAnchor(
      menuChildren: [
        if (allowAll)
          MenuItemButton(
            onPressed: () => onChanged(null),
            child: const Text('Todos os vendedores'),
          ),
        for (final seller in sellers)
          MenuItemButton(
            onPressed: () => onChanged(seller.id),
            child: Text(
              seller.active ? seller.name : '${seller.name} (inativo)',
            ),
          ),
      ],
      builder: (context, controller, _) => InputChip(
        avatar: const Icon(Icons.badge_outlined),
        label: Text(current?.name ?? 'Todos os vendedores'),
        selected: current != null,
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        onDeleted: current == null || !allowAll ? null : () => onChanged(null),
        deleteButtonTooltipMessage: 'Todos os vendedores',
      ),
    );
  }
}

/// Escolhe um cliente da lista, com busca por nome, titular, cidade ou
/// protocolo.
Future<AdminClient?> pickAdminClient(
  BuildContext context,
  List<AdminClient> clients, {
  String title = 'Escolher cliente',
}) {
  return showModalBottomSheet<AdminClient>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _SearchSheet<AdminClient>(
      title: title,
      hint: 'Buscar cliente',
      items: clients,
      text: (c) => '${c.businessName} ${c.ownerName} ${c.city} ${c.protocol}',
      sortKey: (c) => c.businessName,
      itemBuilder: (context, c) => ClientCard(
        businessName: c.businessName,
        ownerName: c.ownerName,
        city: c.city,
        protocol: c.protocol,
        status: c.status.name,
        onTap: () => Navigator.pop(context, c),
      ),
    ),
  );
}

/// Escolhe um produto ativo e se é fardo ou unidade.
Future<({AdminProduct product, bool pack})?> pickAdminProduct(
  BuildContext context,
  List<AdminProduct> products,
) {
  return showModalBottomSheet<({AdminProduct product, bool pack})>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _SearchSheet<AdminProduct>(
      title: 'Incluir produto',
      hint: 'Buscar produto ou código',
      items: products.where((p) => p.active).toList(),
      text: (p) => '${p.name} ${p.code}',
      sortKey: (p) => p.name,
      itemBuilder: (context, p) => Card.outlined(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.xs,
            children: [
              Text(p.name, style: Theme.of(context).textTheme.titleMedium),
              Text(
                '${p.code} · fardo com ${p.unitsPerPack} un.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  OutlinedButton(
                    onPressed: () =>
                        Navigator.pop(context, (product: p, pack: true)),
                    child: Text('Fardo ${formatCents(p.packPriceCents)}'),
                  ),
                  OutlinedButton(
                    onPressed: () =>
                        Navigator.pop(context, (product: p, pack: false)),
                    child: Text('Unidade ${formatCents(p.unitPriceCents)}'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SearchSheet<T> extends StatefulWidget {
  const _SearchSheet({
    required this.title,
    required this.hint,
    required this.items,
    required this.text,
    required this.sortKey,
    required this.itemBuilder,
  });

  final String title;
  final String hint;
  final List<T> items;
  final String Function(T) text;
  final String Function(T) sortKey;
  final Widget Function(BuildContext, T) itemBuilder;

  @override
  State<_SearchSheet<T>> createState() => _SearchSheetState<T>();
}

class _SearchSheetState<T> extends State<_SearchSheet<T>> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = normalizeForSearch(_query);
    final shown =
        widget.items
            .where(
              (item) =>
                  q.isEmpty ||
                  normalizeForSearch(widget.text(item)).contains(q),
            )
            .toList()
          ..sort((a, b) => compareNames(widget.sortKey(a), widget.sortKey(b)));
    return FractionallySizedBox(
      heightFactor: 0.85,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.maxContentWidth),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                SearchField(
                  hint: widget.hint,
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: AppSpacing.sm),
                Expanded(
                  child: shown.isEmpty
                      ? const EmptyState(
                          icon: Icons.search_off,
                          title: 'Nada encontrado',
                        )
                      : ListView.separated(
                          itemCount: shown.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.xs),
                          itemBuilder: (context, i) =>
                              widget.itemBuilder(context, shown[i]),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Fileira de chips de filtro que rola para o lado no celular, em vez de
/// quebrar em várias linhas e tomar a tela.
class ChipRow extends StatelessWidget {
  const ChipRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(spacing: AppSpacing.xs, children: children),
    );
  }
}
