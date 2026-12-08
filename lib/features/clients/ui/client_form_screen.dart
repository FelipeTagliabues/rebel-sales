import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_text_field.dart';
import '../../../core/ui/bottom_action_bar.dart';
import '../../../core/ui/buttons.dart';
import '../../../core/ui/confirm_dialog.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/responsive.dart';
import '../../../core/ui/section_header.dart';
import '../data/client_repository.dart';
import '../domain/client_input.dart';

/// Cria ([clientId] nulo) ou edita um cliente.
/// Ao salvar, fecha devolvendo o [Client] gravado.
class ClientFormScreen extends ConsumerWidget {
  const ClientFormScreen({super.key, this.clientId});

  final String? clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = clientId;
    if (id == null) return const _ClientForm(null);

    final client = ref
        .watch(clientsProvider)
        .value
        ?.where((c) => c.id == id)
        .firstOrNull;
    if (client == null) {
      return Scaffold(appBar: AppBar(), body: const LoadingView());
    }
    return _ClientForm(client);
  }
}

class _ClientForm extends ConsumerStatefulWidget {
  const _ClientForm(this.client);

  final Client? client;

  @override
  ConsumerState<_ClientForm> createState() => _ClientFormState();
}

class _ClientFormState extends ConsumerState<_ClientForm> {
  final _formKey = GlobalKey<FormState>();
  late final _ownerName = _controller(widget.client?.ownerName);
  late final _businessName = _controller(widget.client?.businessName);
  late final _phone = _controller(widget.client?.phone);
  late final _street = _controller(widget.client?.street);
  late final _number = _controller(widget.client?.number);
  late final _neighborhood = _controller(widget.client?.neighborhood);
  late final _city = _controller(widget.client?.city);
  late final _state = _controller(widget.client?.state);
  late final _notes = _controller(widget.client?.notes);
  final _controllers = <TextEditingController>[];
  var _dirty = false;
  var _saving = false;

  TextEditingController _controller(String? text) {
    final controller = TextEditingController(text: text);
    _controllers.add(controller);
    return controller;
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final input = ClientInput(
      ownerName: _ownerName.text,
      businessName: _businessName.text,
      phone: _phone.text,
      street: _street.text,
      number: _number.text,
      neighborhood: _neighborhood.text,
      city: _city.text,
      state: _state.text,
      notes: _notes.text,
    );
    final repository = ref.read(clientRepositoryProvider);
    try {
      final id = widget.client?.id;
      final saved = id == null
          ? await repository.create(input)
          : await repository.update(id, input);
      if (mounted) context.pop(saved);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível salvar: $error')),
      );
    }
  }

  Future<void> _discard() async {
    final discard = await confirm(
      context,
      title: 'Descartar o que foi digitado?',
      action: 'Descartar',
    );
    if (discard && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final client = widget.client;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _discard();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(client == null ? 'Novo cliente' : client.protocol),
        ),
        body: Form(
          key: _formKey,
          onChanged: () {
            if (!_dirty) setState(() => _dirty = true);
          },
          // Column, e não ListView, para a validação alcançar todo campo.
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(
              left: AppSpacing.md,
              right: AppSpacing.md,
              bottom: AppSpacing.lg,
            ),
            child: ContentWidth(
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.sm,
                  children: [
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
                      autofillHints: const [AutofillHints.name],
                    ),
                    AppTextField(
                      controller: _phone,
                      label: 'Telefone',
                      required: true,
                      keyboardType: TextInputType.phone,
                      autofillHints: const [AutofillHints.telephoneNumber],
                    ),
                    const SectionHeader('Endereço'),
                    FieldPair(
                      flex: (3, 1),
                      first: AppTextField(
                        controller: _street,
                        label: 'Rua',
                        required: true,
                        textCapitalization: TextCapitalization.words,
                        autofillHints: const [AutofillHints.streetAddressLine1],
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
                        autofillHints: const [AutofillHints.addressCity],
                      ),
                      second: AppTextField(
                        controller: _state,
                        label: 'UF (opcional)',
                        maxLength: 2,
                        textCapitalization: TextCapitalization.characters,
                        autofillHints: const [AutofillHints.addressState],
                      ),
                    ),
                    AppTextField(
                      controller: _neighborhood,
                      label: 'Bairro (opcional)',
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SectionHeader('Observações'),
                    AppTextField(
                      controller: _notes,
                      label: 'Observações (opcional)',
                      minLines: 2,
                      maxLines: 4,
                      textInputAction: TextInputAction.newline,
                      keyboardType: TextInputType.multiline,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: BottomActionBar(
          liftWithKeyboard: true,
          action: PrimaryButton(
            label: 'Salvar cliente',
            icon: Icons.check,
            busy: _saving,
            onPressed: _save,
          ),
        ),
      ),
    );
  }
}
