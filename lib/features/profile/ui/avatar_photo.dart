import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/person_avatar.dart';
import '../data/profile_gateway.dart';

/// Foto de perfil de alguém da equipe, pelo caminho no servidor. Sem foto,
/// enquanto carrega ou sem internet: as iniciais.
class AvatarPhoto extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final path = this.path;
    final photo = path == null
        ? null
        : ref.watch(avatarBytesProvider(path)).value;
    return PersonAvatar(name: name, photo: photo, size: size);
  }
}
