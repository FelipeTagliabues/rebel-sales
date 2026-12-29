import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_card.dart';
import '../../../core/ui/confirm_dialog.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/search_field.dart';
import '../../../core/ui/status_chip.dart';
import '../../../core/ui/text_prompt.dart';
import '../data/admin_gateway.dart';
import '../data/admin_providers.dart';
import '../domain/admin_models.dart';
import '../domain/catalog_admin.dart';
import 'admin_page.dart';

/// Catálogo: categorias (ordem, nome, excluir vazia) e produtos (cadastro,
/// preço, ativo). Os aparelhos dos vendedores recebem as mudanças na próxima
/// sincronização; pedidos já feitos guardam o preço da venda.
class AdminCatalogScreen extends ConsumerStatefulWidget {
  const AdminCatalogScreen({super.key});

  @override
  ConsumerState<AdminCatalogScreen> createState() => _AdminCatalogScreenState();
}

class _AdminCatalogScreenState extends ConsumerState<AdminCatalogScreen> {
  String _query = '';
  bool _showInactive = false;

  void _reload() => ref
    ..invalidate(adminCategoriesProvider)
    ..invalidate(adminProductsProvider);

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(adminCategoriesProvider);
    final products = ref.watch(adminProductsProvider);

    return AdminPage(
      title: 'Catálogo',
      actions: [
        IconButton(
          tooltip: 'Nova categoria',
          icon: const Icon(Icons.create_new_folder_outlined),
          onPressed: () => _newCategory(categories.value ?? const []),
        ),
        IconButton(
          tooltip: 'Atualizar',
          icon: const Icon(Icons.refresh),
          onPressed: _reload,
        ),
      ],
      floatingAction: FloatingActionButton.extended(
        onPressed: categories.value == null || products.value == null
            ? null
            : () => _editProduct(null, categories.value!, products.value!),
        icon: const Icon(Icons.add),
        label: const Text('Novo produto'),
      ),
      body: AdminAsync(
        value: categories,
        onRetry: _reload,
        data: (allCategories) => AdminAsync(
          value: products,
          onRetry: _reload,
          data: (allProducts) =>
              _content(orderedCategories(allCategories), allProducts),
        ),
      ),
    );
  }

  Widget _content(List<AdminCategory> categories, List<AdminProduct> all) {
    final theme = Theme.of(context);
    final shown = filterProducts(
      all,
      query: _query,
      includeInactive: _showInactive,
    );
    final searching = _query.trim().isNotEmpty;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xl * 3,
      ),
      children: [
        SearchField(
          hint: 'Buscar produto ou código',
          onChanged: (value) => setState(() => _query = value),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Mostrar produtos inativos'),
          value: _showInactive,
          onChanged: (value) => setState(() => _showInactive = value),
        ),
        if (categories.isEmpty)
          const EmptyState(
            icon: Icons.inventory_2_outlined,
            title: 'Nenhuma categoria',
            message:
                'Crie uma categoria no botão do topo para cadastrar '
                'produtos.',
          ),
        for (final (index, category) in categories.indexed) ...[
          if (!searching || shown.any((p) => p.categoryId == category.id)) ...[
            _CategoryHeader(
              category: category,
              count: activeProductsIn(category.id, all),
              canMoveUp: index > 0,
              canMoveDown: index < categories.length - 1,
              onAction: (action) =>
                  _categoryAction(action, category, categories, all),
            ),
            for (final p in shown.where((p) => p.categoryId == category.id))
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: _ProductTile(
                  product: p,
                  onTap: () => _editProduct(p, categories, all),
                ),
              ),
            if (!shown.any((p) => p.categoryId == category.id))
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Text(
                  'Nenhum produto nesta categoria.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ],
        if (searching && shown.isEmpty)
          const EmptyState(icon: Icons.search_off, title: 'Nenhum produto'),
      ],
    );
  }

  Future<void> _save(Future<void> Function() action, String success) async {
    final ok = await runAdminAction(context, action, success: success);
    if (ok) _reload();
  }

  Future<void> _newCategory(List<AdminCategory> categories) async {
    final name = await askText(
      context,
      title: 'Nova categoria',
      label: 'Nome da categoria',
      action: 'Criar',
    );
    if (name == null || !mounted) return;
    final last = orderedCategories(categories).lastOrNull?.sortOrder ?? 0;
    await _save(
      () => ref
          .read(adminGatewayProvider)
          .saveCategory(
            AdminCategory(
              id: const Uuid().v4(),
              name: name,
              sortOrder: last + 10,
            ),
          ),
      'Categoria criada.',
    );
  }

  Future<void> _categoryAction(
    _CategoryAction action,
    AdminCategory category,
    List<AdminCategory> ordered,
    List<AdminProduct> products,
  ) async {
    final gateway = ref.read(adminGatewayProvider);
    switch (action) {
      case _CategoryAction.rename:
        final name = await askText(
          context,
          title: 'Renomear categoria',
          label: 'Nome da categoria',
          action: 'Salvar',
          initial: category.name,
        );
        if (name == null) return;
        await _save(
          () => gateway.saveCategory(
            AdminCategory(
              id: category.id,
              name: name,
              sortOrder: category.sortOrder,
            ),
          ),
          'Categoria renomeada.',
        );
      case _CategoryAction.up || _CategoryAction.down:
        final changes = moveCategory(
          ordered,
          category.id,
          action == _CategoryAction.up ? -1 : 1,
        );
        await _save(() async {
          for (final c in changes) {
            await gateway.saveCategory(c);
          }
        }, 'Ordem salva.');
      case _CategoryAction.remove:
        final inside = products
            .where((p) => p.categoryId == category.id)
            .length;
        if (inside > 0) {
          showAdminMessage(
            context,
            'A categoria tem $inside produto(s). Mude-os de categoria antes '
            'de excluir.',
          );
          return;
        }
        final ok = await confirm(
          context,
          title: 'Excluir a categoria ${category.name}?',
          message:
              'Ela some do catálogo dos vendedores. Os pedidos antigos '
              'não mudam.',
          action: 'Excluir',
        );
        if (!ok) return;
        await _save(
          () => gateway.saveCategory(
            AdminCategory(
              id: category.id,
              name: category.name,
              sortOrder: category.sortOrder,
              deletedAt: DateTime.now().toUtc(),
            ),
          ),
          'Categoria excluída.',
        );
    }
  }

  Future<void> _editProduct(
    AdminProduct? product,
    List<AdminCategory> categories,
    List<AdminProduct> all,
  ) async {
    final saved = await showDialog<AdminProduct>(
      context: context,
      builder: (context) =>
          _ProductDialog(product: product, categories: categories, others: all),
    );
    if (saved == null || !mounted) return;
    await _save(
      () => ref.read(adminGatewayProvider).saveProduct(saved),
      product == null ? 'Produto cadastrado.' : 'Produto salvo.',
    );
  }
}

enum _CategoryAction { rename, up, down, remove }

class _CategoryHeader extends StatelessWidget {
  const _CategoryHeader({
    required this.category,
    required this.count,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onAction,
  });

  final AdminCategory category;
  final int count;
  final bool canMoveUp;
  final bool canMoveDown;
  final ValueChanged<_CategoryAction> onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${category.name} ($count)',
              style: theme.textTheme.titleMedium,
            ),
          ),
          PopupMenuButton<_CategoryAction>(
            tooltip: 'Opções da categoria ${category.name}',
            onSelected: onAction,
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: _CategoryAction.rename,
                child: Text('Renomear'),
              ),
              if (canMoveUp)
                const PopupMenuItem(
                  value: _CategoryAction.up,
                  child: Text('Subir'),
                ),
              if (canMoveDown)
                const PopupMenuItem(
                  value: _CategoryAction.down,
                  child: Text('Descer'),
                ),
              const PopupMenuItem(
                value: _CategoryAction.remove,
                child: Text('Excluir categoria'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProductTile extends StatelessWidget {
  const _ProductTile({required this.product, required this.onTap});

  final AdminProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return AppCard(
      onTap: onTap,
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.xxs,
              children: [
                Text(product.name, style: theme.textTheme.titleSmall),
                Text(
                  '${product.code} · fardo com ${product.unitsPerPack} un.',
                  style: muted,
                ),
                if (!product.active)
                  const StatusChip(
                    label: 'Inativo',
                    tone: StatusTone.neutral,
                    icon: Icons.visibility_off_outlined,
                  ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${formatCents(product.unitPriceCents)} un.',
                style: theme.textTheme.titleSmall,
              ),
              Text(
                '${formatCents(product.packPriceCents)} fardo',
                style: muted,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProductDialog extends StatefulWidget {
  const _ProductDialog({
    required this.product,
    required this.categories,
    required this.others,
  });

  final AdminProduct? product;
  final List<AdminCategory> categories;
  final List<AdminProduct> others;

  @override
  State<_ProductDialog> createState() => _ProductDialogState();
}

class _ProductDialogState extends State<_ProductDialog> {
  late final AdminProduct? _p = widget.product;
  late final _id = _p?.id ?? const Uuid().v4();
  late final _code = TextEditingController(text: _p?.code ?? '');
  late final _name = TextEditingController(text: _p?.name ?? '');
  late final _units = TextEditingController(
    text: _p == null ? '' : '${_p.unitsPerPack}',
  );
  late final _price = TextEditingController(
    text: _p == null ? '' : centsToText(_p.unitPriceCents),
  );
  late final _description = TextEditingController(text: _p?.description ?? '');
  late String? _categoryId =
      _p?.categoryId ?? widget.categories.firstOrNull?.id;
  late bool _active = _p?.active ?? true;
  bool _tried = false;

  @override
  void dispose() {
    for (final c in [_code, _name, _units, _price, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, String> get _problems => productProblems(
    id: _id,
    code: _code.text,
    name: _name.text,
    categoryId: _categoryId,
    unitsPerPack: _units.text,
    unitPrice: _price.text,
    others: widget.others,
  );

  void _submit() {
    setState(() => _tried = true);
    if (_problems.isNotEmpty) return;
    Navigator.pop(
      context,
      AdminProduct(
        id: _id,
        code: _code.text,
        categoryId: _categoryId!,
        name: _name.text,
        unitsPerPack: int.parse(_units.text.trim()),
        unitPriceCents: parseCents(_price.text)!,
        description: _description.text,
        imagePath: _p?.imagePath,
        active: _active,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final problems = _tried ? _problems : const <String, String>{};
    final units = int.tryParse(_units.text.trim());
    final price = parseCents(_price.text);
    void refresh(String _) => setState(() {});

    return AlertDialog(
      title: Text(_p == null ? 'Novo produto' : 'Editar produto'),
      scrollable: true,
      content: SizedBox(
        width: AppSizes.maxContentWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.sm,
          children: [
            TextField(
              controller: _code,
              onChanged: refresh,
              decoration: InputDecoration(
                labelText: 'Código',
                errorText: problems['code'],
              ),
            ),
            TextField(
              controller: _name,
              onChanged: refresh,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Nome',
                errorText: problems['name'],
              ),
            ),
            DropdownMenu<String>(
              label: const Text('Categoria'),
              expandedInsets: EdgeInsets.zero,
              initialSelection: _categoryId,
              errorText: problems['category'],
              onSelected: (id) => setState(() => _categoryId = id),
              dropdownMenuEntries: [
                for (final c in widget.categories)
                  DropdownMenuEntry(value: c.id, label: c.name),
              ],
            ),
            TextField(
              controller: _units,
              onChanged: refresh,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: 'Unidades por fardo',
                errorText: problems['units'],
              ),
            ),
            TextField(
              controller: _price,
              onChanged: refresh,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: InputDecoration(
                labelText: 'Preço da unidade',
                prefixText: 'R\$ ',
                errorText: problems['price'],
                helperText: units != null && units > 0 && price != null
                    ? 'Fardo: ${formatCents(units * price)}'
                    : 'O fardo custa unidades × preço da unidade',
              ),
            ),
            TextField(
              controller: _description,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Descrição (opcional)',
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ativo'),
              subtitle: const Text('Inativo some do catálogo dos vendedores'),
              value: _active,
              onChanged: (value) => setState(() => _active = value),
            ),
            if (_p != null)
              Text(
                'Mudar o preço vale para os próximos pedidos; os já feitos '
                'guardam o preço da venda.',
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
        FilledButton(onPressed: _submit, child: const Text('Salvar')),
      ],
    );
  }
}
