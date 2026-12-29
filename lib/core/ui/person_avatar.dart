import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../theme/app_tokens.dart';

/// Iniciais do nome: "Maria da Silva" vira "MS" (sem "da", "de"...);
/// vazio vira "?".
String initialsOf(String name) {
  const connectors = {'da', 'de', 'do', 'das', 'dos', 'e'};
  final all = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  final words = all
      .where((w) => !connectors.contains(w.toLowerCase()))
      .toList();
  final use = words.isEmpty ? all.toList() : words;
  if (use.isEmpty) return '?';
  final last = use.length > 1 ? use.last[0] : '';
  return (use.first[0] + last).toUpperCase();
}

/// Foto da pessoa, ou as iniciais quando não há foto (ou ela não carregou).
class PersonAvatar extends StatelessWidget {
  const PersonAvatar({
    super.key,
    required this.name,
    this.photo,
    this.size = AppSizes.avatar,
  });

  final String name;
  final Uint8List? photo;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final photo = this.photo;
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: size / 2,
        backgroundColor: colors.primaryContainer,
        foregroundColor: colors.onPrimaryContainer,
        foregroundImage: photo == null ? null : MemoryImage(photo),
        child: Text(
          initialsOf(name),
          style: TextStyle(fontSize: size * 0.38, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
