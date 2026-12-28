import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_text_field.dart';
import '../../../core/ui/buttons.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/responsive.dart';
import '../../../core/ui/section_header.dart';
import '../data/admin_gateway.dart';
import '../data/admin_providers.dart';
import '../domain/admin_models.dart';
import 'admin_page.dart';

/// Cadastro e edição de cliente pela administradora. Cliente novo dela já
/// entra aprovado, com protocolo `A-0001` gerado pelo servidor. O vendedor
/// de um cliente não muda (os pedidos e as rotas são dele).
class AdminClientFormScreen extends ConsumerWidget {
  const AdminClientFormScreen({super.key, this.clientId});

  final String? clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = clientId;
    final sellers = ref.watch(sellersProvider);
    if (id == null) {
      return AdminAsync(
        value: sellers,
        onRetry: () => ref.invalidate(teamProvider),
        data: (sellers) => _Form(sellers: sellers),
      );
    }
    final clients = ref.watch(adminClientsProvider);
    return AdminAsync(
      value: clients,
      onRetry: () => ref.invalidate(adminClientsProvider),
      data: (all) {
        final client = all.where((c) => c.id == id).firstOrNull;
        if (client == null) {
          return const AdminPage(
            title: 'Editar cliente',
            body: EmptyState(
              icon: Icons.person_off_outlined,
              title: 'Cliente não encontrado',
            ),
          );
        }
        return _Form(sellers: sellers.value ?? const [], client: client);
      },
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.sellers, this.client});

  final List<TeamMember> sellers;
  final AdminClient? client;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  final _form = GlobalKey<FormState>();
  late final AdminClient? _client = widget.client;
  late String? _sellerId = _client?.sellerId;
  late final _businessName = _text(_client?.businessName);
  late final _ownerName = _text(_client?.ownerName);
  late final _phone = _text(_client?.phone);
  late final _street = _text(_client?.street);
  late final _number = _text(_client?.number);
  late final _city = _text(_client?.city);
  late final _state = _text(_client?.state);
  late final _neighborhood = _text(_client?.neighborhood);
  late final _notes = _text(_client?.notes);
  bool _saving = false;
  bool _sellerMissing = false;

  TextEditingController _text(String? value) =>
      TextEditingController(text: value ?? '');

  @override
  void dispose() {
    for (final c in [
      _businessName,
      _ownerName,
      _phone,
      _street,
      _number,
      _city,
      _state,
      _neighborhood,
      _notes,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final valid = _form.currentState!.validate();
    setState(() => _sellerMissing = _sellerId == null);
    if (!valid || _sellerId == null) return;
    final current = _client;
    final client = AdminClient(
      id: current?.id ?? const Uuid().v4(),
      protocol: current?.protocol ?? '',
      sellerId: _sellerId!,
      ownerName: _ownerName.text,
      businessName: _businessName.text,
      street: _street.text,
      number: _number.text,
      city: _city.text,
      phone: _phone.text,
      neighborhood: _neighborhood.text,
      state: _state.text,
      notes: _notes.text,
      status: current?.status ?? ClientStatus.approved,
    );
    setState(() => _saving = true);
    final gateway = ref.read(adminGatewayProvider);
    final ok = await runAdminAction(
      context,
      () => current == null
          ? gateway.createClient(client)
          : gateway.updateClient(client),
      success: current == null ? 'Cliente cadastrado.' : 'Cliente salvo.',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (!ok) return;
    ref.invalidate(adminClientsProvider);
    current == null
        ? context.pushReplacement(Routes.adminClient(client.id))
        : context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final editing = _client != null;
    final theme = Theme.of(context);
    final seller = widget.sellers.where((s) => s.id == _sellerId).firstOrNull;
    final activeSellers = widget.sellers.where((s) => s.active).toList();

    return AdminPage(
      title: editing ? 'Editar ${_client.protocol}' : 'Novo cliente',
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            ContentWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.sm,
                children: [
                  const SectionHeader('Vendedor', padding: EdgeInsets.zero),
                  if (editing)
                    Text(
                      '${seller?.name ?? 'Vendedor'} (não muda depois do '
                      'cadastro)',
                      style: theme.textTheme.bodyMedium,
                    )
                  else if (activeSellers.isEmpty)
                    Text(
                      'Nenhum vendedor ativo. Cadastre um em Equipe.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    )
                  else
                    DropdownMenu<String>(
                      key: const ValueKey('seller'),
                      label: const Text('Vendedor do cliente'),
                      expandedInsets: EdgeInsets.zero,
                      initialSelection: _sellerId,
                      errorText: _sellerMissing ? 'Escolha o vendedor' : null,
                      onSelected: (id) => setState(() {
                        _sellerId = id;
                        _sellerMissing = false;
                      }),
                      dropdownMenuEntries: [
                        for (final s in activeSellers)
                          DropdownMenuEntry(value: s.id, label: s.name),
                      ],
                    ),
                  const SectionHeader('Estabelecimento'),
                  AppTextField(
                    controller: _businessName,
                    label: 'Nome do estabelecimento',
                    required: true,
                    textCapitalization: TextCapitalization.words,
                  ),
                  AppTextField(
                    controller: _ownerName,
                    label: 'Nome completo do titular',
                    required: true,
                    textCapitalization: TextCapitalization.words,
                  ),
                  AppTextField(
                    controller: _phone,
                    label: 'Telefone',
                    required: true,
                    keyboardType: TextInputType.phone,
                  ),
                  const SectionHeader('Endereço'),
                  FieldPair(
                    flex: (3, 1),
                    first: AppTextField(
                      controller: _street,
                      label: 'Rua',
                      required: true,
                      textCapitalization: TextCapitalization.words,
                    ),
                    second: AppTextField(
                      controller: _number,
                      label: 'Número',
                      required: true,
                      textCapitalization: TextCapitalization.characters,
                    ),
                  ),
                  FieldPair(
                    flex: (3, 1),
                    first: AppTextField(
                      controller: _city,
                      label: 'Cidade',
                      required: true,
                      textCapitalization: TextCapitalization.words,
                    ),
                    second: AppTextField(
                      controller: _state,
                      label: 'UF (opcional)',
                      maxLength: 2,
                      textCapitalization: TextCapitalization.characters,
                    ),
                  ),
                  AppTextField(
                    controller: _neighborhood,
                    label: 'Bairro (opcional)',
                    textCapitalization: TextCapitalization.words,
                  ),
                  AppTextField(
                    controller: _notes,
                    label: 'Observações (opcional)',
                    minLines: 2,
                    maxLines: 4,
                    textInputAction: TextInputAction.newline,
                    keyboardType: TextInputType.multiline,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  PrimaryButton(
                    label: 'Salvar cliente',
                    icon: Icons.check,
                    busy: _saving,
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
