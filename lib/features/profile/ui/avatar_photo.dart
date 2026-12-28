import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/person_avatar.dart';

/// Foto de perfil de alguém da equipe, pelo caminho no servidor; sem foto,
/// as iniciais.
class AvatarPhoto extends StatelessWidget {
  const AvatarPhoto({
    super.key,
    required this.name,
    this.path,
    this.size = AppSizes.avatar,
  });

  final String name;
  final String? path;
  final double size;

  @override
  Widget build(BuildContext context) => PersonAvatar(name: name, size: size);
}
