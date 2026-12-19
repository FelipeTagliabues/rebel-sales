import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/format.dart';
import '../../../core/router.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_card.dart';
import '../../../core/ui/app_text_field.dart';
import '../../../core/ui/bottom_action_bar.dart';
import '../../../core/ui/buttons.dart';
import '../../../core/ui/confirm_dialog.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/responsive.dart';
import '../../../core/ui/section_header.dart';
import '../../../core/ui/step_indicator.dart';
import '../../catalog/ui/catalog_list.dart';
import '../../clients/data/client_repository.dart';
import '../../clients/ui/client_list.dart';
import '../../clients/ui/client_view.dart';
import '../data/order_repository.dart';
import '../domain/order_draft.dart';
import 'item_sheet.dart';

enum _Step { client, items, review }

/// Novo pedido ([orderId] nulo): cliente → itens → revisão. A partir do
/// primeiro item, cada alteração vai para o rascunho, retomado na próxima vez.
/// Edição: começa na revisão e não usa rascunho.
class OrderEditorScreen extends ConsumerStatefulWidget {
  const OrderEditorScreen({super.key, this.orderId, this.initialClientId});

  final String? orderId;

  /// Pedido novo já com este cliente (vindo do checklist da rota). Se houver
  /// rascunho, ele vence: nada se perde.
  final String? initialClientId;

  @override
  ConsumerState<OrderEditorScreen> createState() => _OrderEditorScreenState();
}

class _OrderEditorScreenState extends ConsumerState<OrderEditorScreen> {
  final _payment = TextEditingController();
  final _notes = TextEditingController();
  final _lines = <OrderLine>[];
  Client? _client;
  late var _step = _isNew ? _Step.client : _Step.review;
  var _loading = true;
  var _changed = false;
  var _saving = false;
  var _hasDraft = false;

  bool get _isNew => widget.orderId == null;

  /// Primeiro passo: dali, "voltar" sai da tela.
  bool get _atFirstStep => _step == (_isNew ? _Step.client : _Step.review);

  @override
  void initState() {
    super.initState();
    _isNew ? _loadDraft() : _load(widget.orderId!);
  }

  @override
  void dispose() {
    _payment.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load(String orderId) async {
    final repository = ref.read(orderRepositoryProvider);
    final clients = ref.read(clientRepositoryProvider);
    final order = await repository.find(orderId);
    final items = await repository.items(orderId);
    final client = await clients.find(order.clientId);
    if (!mounted) return;
    setState(() {
      _client = client;
      _lines.addAll(items.map(OrderLine.fromItem));
      _payment.text = order.paymentMethod ?? '';
      _notes.text = order.notes ?? '';
      _loading = false;
    });
  }

  Future<void> _loadDraft() async {
    final draft = await ref.read(orderRepositoryProvider).loadDraft();
    final client = draft == null
        ? null
        : await ref.read(clientRepositoryProvider).find(draft.clientId);
    final initialId = widget.initialClientId;
    final initial = draft == null && initialId != null
        ? await ref.read(clientRepositoryProvider).find(initialId)
        : null;
    if (!mounted) return;
    setState(() {
      if (initial != null) {
        _client = initial;
        _step = _Step.items;
      }
      if (draft != null) {
        _hasDraft = true;
        _client = client;
        _lines.addAll(draft.lines);
        _payment.text = draft.paymentMethod;
        _notes.text = draft.notes;
        if (client != null) {
          _step = _lines.isEmpty ? _Step.items : _Step.review;
        }
      }
      _loading = false;
    });
  }

  OrderDraft get _current => OrderDraft(
    clientId: _client!.id,
    lines: List.of(_lines),
    paymentMethod: _payment.text,
    notes: _notes.text,
  );

  /// Chamar depois de toda alteração.
  Future<void> _keepDraft() async {
    if (!_isNew || _saving || _client == null) return;
    if (!_hasDraft && _lines.isEmpty) return;
    if (!_hasDraft) setState(() => _hasDraft = true);
    try {
      await ref.read(orderRepositoryProvider).saveDraft(_current);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível guardar o rascunho: $error')),
      );
    }
  }

  void _change(VoidCallback change) {
    setState(() {
      change();
      _changed = true;
    });
    _keepDraft();
  }

  Future<void> _discardDraft() async {
    final discard = await confirm(
      context,
      title: 'Descartar este pedido?',
      message: 'O rascunho será apagado.',
      action: 'Descartar',
    );
    if (!discard || !mounted) return;
    _saving = true;
    await ref.read(orderRepositoryProvider).discardDraft();
    if (mounted) context.go(Routes.home);
  }

  void _goTo(_Step step) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _step = step);
  }

  void _selectClient(Client client) {
    if (_client != null && _client!.id != client.id) _changed = true;
    _client = client;
    _keepDraft();
    _goTo(_isNew && _lines.isEmpty ? _Step.items : _Step.review);
  }

  Future<void> _createClient() async {
    final client = await context.push<Client>(Routes.newClient);
    if (client != null && mounted) _selectClient(client);
  }

  Future<void> _addProduct(Product product) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final line = await showItemSheet(
      context,
      OrderLine.fromProduct(product),
      isNew: true,
    );
    if (line == null || !mounted) return;
    _change(() => _lines.add(line));
  }

  Future<void> _editLine(int index) async {
    final line = await showItemSheet(context, _lines[index], isNew: false);
    if (line == null || !mounted) return;
    _change(() => _lines[index] = line);
  }

  Future<void> _back() async {
    if (!_atFirstStep) {
      _goTo(switch (_step) {
        _Step.review => _Step.items,
        _Step.items => _isNew ? _Step.client : _Step.review,
        _Step.client => _Step.review,
      });
      return;
    }
    // Só a edição chega aqui: o pedido novo sai direto e fica no rascunho.
    final discard = await confirm(
      context,
      title: 'Descartar as alterações?',
      action: 'Descartar',
    );
    if (discard && mounted) context.pop();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final draft = _current;
    final repository = ref.read(orderRepositoryProvider);
    try {
      final id = widget.orderId;
      final order = id == null
          ? await repository.create(draft)
          : await repository.update(id, draft);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Pedido ${formatOrderNumber(order.number)} gravado.'),
        ),
      );
      // Pedido novo abre o detalhe; edição volta para ele.
      id == null ? context.go(Routes.order(order.id)) : context.pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível gravar: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _isNew ? 'Novo pedido' : 'Editar pedido';
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: const LoadingView(),
      );
    }
    final actions = [
      if (_hasDraft)
        IconButton(
          tooltip: 'Descartar pedido',
          icon: const Icon(Icons.delete_forever_outlined),
          onPressed: _discardDraft,
        ),
    ];
    return PopScope(
      canPop: _atFirstStep && (_isNew || !_changed),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _back();
      },
      child: switch (_step) {
        _Step.client => Scaffold(
          appBar: AppBar(
            title: const Text('Escolha o cliente'),
            actions: actions,
          ),
          body: _withSteps(ClientList(onSelected: _selectClient)),
          bottomNavigationBar: BottomActionBar(
            action: SecondaryButton(
              label: 'Novo cliente',
              icon: Icons.person_add_alt,
              onPressed: _createClient,
            ),
          ),
        ),
        _Step.items => Scaffold(
          appBar: AppBar(title: Text(_client!.businessName), actions: actions),
          body: _withSteps(CatalogList(onSelected: _addProduct)),
          bottomNavigationBar: _TotalBar(
            lines: _lines,
            action: 'Revisar',
            onPressed: _lines.isEmpty ? null : () => _goTo(_Step.review),
          ),
        ),
        _Step.review => Scaffold(
          appBar: AppBar(title: Text(title), actions: actions),
          body: _withSteps(_buildReview()),
          bottomNavigationBar: _TotalBar(
            lines: _lines,
            action: _isNew ? 'Confirmar pedido' : 'Salvar alterações',
            busy: _saving,
            onPressed: _lines.isEmpty ? null : _save,
          ),
        ),
      },
    );
  }

  /// No pedido novo, mostra em que passo se está.
  Widget _withSteps(Widget body) {
    if (!_isNew) return body;
    return Column(
      children: [
        ContentWidth(
          child: StepIndicator(
            steps: const ['Cliente', 'Itens', 'Revisão'],
            current: _step.index,
          ),
        ),
        Expanded(child: body),
      ],
    );
  }

  Widget _buildReview() {
    return ContentWidth(
      child: ListView(
        padding: const EdgeInsets.only(
          left: AppSpacing.md,
          right: AppSpacing.md,
          bottom: AppSpacing.lg,
        ),
        children: [
          const SectionHeader('Cliente'),
          ClientView(
            _client!,
            highlighted: true,
            trailing: TextButton(
              onPressed: () => _goTo(_Step.client),
              child: const Text('Trocar'),
            ),
          ),
          const SectionHeader('Itens do pedido'),
          for (final (index, line) in _lines.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: _LineCard(
                line: line,
                onTap: () => _editLine(index),
                onRemove: () => _change(() => _lines.removeAt(index)),
              ),
            ),
          const SizedBox(height: AppSpacing.xxs),
          SecondaryButton(
            label: 'Adicionar item',
            icon: Icons.add,
            onPressed: () => _goTo(_Step.items),
          ),
          const SectionHeader('Pagamento e observação'),
          AppTextField(
            controller: _payment,
            label: 'Forma de pagamento (opcional)',
            onChanged: (_) => _change(() {}),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            controller: _notes,
            label: 'Observação (opcional)',
            minLines: 2,
            maxLines: 4,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            onChanged: (_) => _change(() {}),
          ),
        ],
      ),
    );
  }
}

/// Item na revisão: toque para ajustar, lixeira para remover.
class _LineCard extends StatelessWidget {
  const _LineCard({
    required this.line,
    required this.onTap,
    required this.onRemove,
  });

  final OrderLine line;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final muted = theme.colorScheme.onSurfaceVariant;

    return AppCard(
      onTap: onTap,
      mergeSemantics: false,
      padding: const EdgeInsets.only(
        left: AppSpacing.md,
        top: AppSpacing.sm,
        bottom: AppSpacing.sm,
        right: AppSpacing.xxs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line.productName, style: text.titleMedium),
                Text(
                  '${formatQuantity(line.quantity, line.saleUnit)} × '
                  '${formatCents(line.priceCents)}',
                  style: text.bodyMedium?.copyWith(color: muted),
                ),
                if (line.priceCents != line.listPriceCents)
                  Text(
                    'Tabela: ${formatCents(line.listPriceCents)}',
                    style: text.bodySmall?.copyWith(color: muted),
                  ),
                Text(
                  formatCents(line.totalCents),
                  style: text.titleMedium?.copyWith(
                    color: AppPalette.of(context).price,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remover item',
            icon: const Icon(Icons.delete_outline),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

class _TotalBar extends StatelessWidget {
  const _TotalBar({
    required this.lines,
    required this.action,
    required this.onPressed,
    this.busy = false,
  });

  final List<OrderLine> lines;
  final String action;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = lines.length;
    return BottomActionBar(
      liftWithKeyboard: true,
      leading: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$count ${count == 1 ? 'item' : 'itens'}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            formatCents(orderTotalCents(lines)),
            style: theme.textTheme.headlineSmall?.copyWith(
              color: AppPalette.of(context).price,
            ),
          ),
        ],
      ),
      action: PrimaryButton(
        label: action,
        expand: false,
        busy: busy,
        onPressed: onPressed,
      ),
    );
  }
}
