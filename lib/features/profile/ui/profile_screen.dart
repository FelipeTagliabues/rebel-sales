import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/ui/responsive.dart';
import '../../auth/data/session_controller.dart';

/// Meu perfil (vendedor e administradora).
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider).value;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Meu perfil')),
      body: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            if (session is SignedIn) ...[
              Text(session.name, style: theme.textTheme.titleLarge),
              Text(session.email, style: theme.textTheme.bodyMedium),
            ],
          ],
        ),
      ),
    );
  }
}
