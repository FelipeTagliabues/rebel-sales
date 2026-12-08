import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Campo de formulário. A aparência vem do `InputDecorationTheme`; aqui fica
/// só o comportamento comum: obrigatório ("Preencha"), teclado e maiúsculas.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    this.required = false,
    this.keyboardType,
    this.textInputAction = TextInputAction.next,
    this.textCapitalization = TextCapitalization.sentences,
    this.maxLength,
    this.minLines,
    this.maxLines = 1,
    this.autofillHints,
    this.inputFormatters,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final bool required;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;
  final TextCapitalization textCapitalization;
  final int? maxLength;
  final int? minLines;
  final int? maxLines;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(labelText: label, counterText: ''),
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      textCapitalization: textCapitalization,
      maxLength: maxLength,
      minLines: minLines,
      maxLines: maxLines,
      autofillHints: autofillHints,
      inputFormatters: inputFormatters,
      onChanged: onChanged,
      validator: required
          ? (value) => (value ?? '').trim().isEmpty ? 'Preencha' : null
          : null,
    );
  }
}
