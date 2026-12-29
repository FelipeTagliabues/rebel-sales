import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show StorageException;

import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/app_card.dart';
import '../../../core/ui/buttons.dart';
import '../../../core/ui/responsive.dart';
import '../../auth/data/session_controller.dart';
import '../data/photo_picker.dart';
import '../data/profile_gateway.dart';
import '../domain/photo_resize.dart';
import 'avatar_photo.dart';

/// Texto curto para a falha ao trocar a foto.
String describePhotoError(Object error) {
  if (error is StorageException) {
    if (error.statusCode == '413') {
      return 'A foto ficou grande demais para o servidor.';
    }
    if (error.statusCode == '403' || error.statusCode == '401') {
      return 'O servidor recusou a foto: sem permissão.';
    }
    return 'O servidor recusou a foto (${error.statusCode}).';
  }
  if (error is StateError) return error.message;
  return 'Sem conexão com o servidor. Tente de novo com internet.';
}

/// Meu perfil (vendedor e administradora): foto e dados de quem entrou.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key, this.camera});

  /// Mostra "Tirar foto"; por padrão, só no celular.
  final bool? camera;

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _change(String userId, {required bool camera}) async {
    setState(() => _error = null);
    final Uint8List? picked;
    try {
      picked = await ref.read(photoPickerProvider)(camera: camera);
    } catch (_) {
      if (mounted) setState(() => _error = 'Não foi possível abrir a foto.');
      return;
    }
    if (picked == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final jpeg = await compute(resizeAvatar, picked);
      if (jpeg == null) {
        throw StateError('O arquivo escolhido não é uma imagem.');
      }
      await ref.read(profileGatewayProvider).upload(userId, jpeg);
      ref.invalidate(myAvatarPathProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Foto trocada.')));
    } catch (error) {
      if (mounted) setState(() => _error = describePhotoError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider).value;
    final theme = Theme.of(context);
    final camera = widget.camera ?? canUseCamera;
    return Scaffold(
      appBar: AppBar(title: const Text('Meu perfil')),
      body: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            if (session is SignedIn) ...[
              Center(
                child: AvatarPhoto(
                  name: session.name,
                  path: ref.watch(myAvatarPathProvider).value,
                  size: AppSizes.avatarLarge,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                session.name,
                style: theme.textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              Text(
                session.email,
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              Text(
                session.isAdmin ? 'Administradora' : 'Vendedor',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Foto de perfil', style: theme.textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Icon(
                          Icons.wifi,
                          size: AppSizes.statusIcon,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            'Precisa de internet para trocar a foto. Sem '
                            'foto, aparecem as iniciais do nome.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    PrimaryButton(
                      label: 'Escolher foto',
                      icon: Icons.photo_library_outlined,
                      busy: _busy,
                      onPressed: () => _change(session.userId, camera: false),
                    ),
                    if (camera) ...[
                      const SizedBox(height: AppSpacing.xs),
                      SecondaryButton(
                        label: 'Tirar foto',
                        icon: Icons.photo_camera_outlined,
                        onPressed: _busy
                            ? null
                            : () => _change(session.userId, camera: true),
                      ),
                    ],
                    if (_error case final error?) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        error,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
