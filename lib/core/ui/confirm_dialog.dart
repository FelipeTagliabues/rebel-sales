import 'package:material_ui/material_ui.dart';

/// Pergunta antes de uma ação que perde dados. `false` se a pessoa desistir.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String action,
  String? message,
  String cancel = 'Voltar',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return result ?? false;
}
