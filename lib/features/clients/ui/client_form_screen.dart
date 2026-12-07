import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/ui/confirm_dialog.dart';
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
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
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
        body: SafeArea(
          child: Form(
            key: _formKey,
            onChanged: () {
              if (!_dirty) setState(() => _dirty = true);
            },
            // Column, e não ListView, para a validação alcançar todo campo.
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _field(_businessName, 'Nome do estabelecimento'),
                  _field(_ownerName, 'Nome completo do titular'),
                  _field(_phone, 'Telefone', keyboard: TextInputType.phone),
                  _field(_street, 'Rua'),
                  _field(_number, 'Número'),
                  _field(_city, 'Cidade'),
                  _field(_neighborhood, 'Bairro (opcional)', required: false),
                  _field(_state, 'UF (opcional)', required: false, length: 2),
                  _field(_notes, 'Observações (opcional)', required: false),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: const Text('Salvar cliente'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = true,
    TextInputType? keyboard,
    int? length,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          counterText: '',
        ),
        maxLength: length,
        keyboardType: keyboard,
        textInputAction: TextInputAction.next,
        textCapitalization: length == null
            ? TextCapitalization.words
            : TextCapitalization.characters,
        validator: required
            ? (value) => (value ?? '').trim().isEmpty ? 'Preencha' : null
            : null,
      ),
    );
  }
}
