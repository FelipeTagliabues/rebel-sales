import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/app.dart';
import 'core/config.dart';
import 'core/sync/sync_gateway.dart';
import 'core/sync/sync_runner.dart';
import 'features/admin/data/admin_gateway.dart';
import 'features/auth/data/session_controller.dart';
import 'features/auth/data/supabase_auth_gateway.dart';
import 'features/profile/data/profile_gateway.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Sem configuração o app abre do mesmo jeito; o login explica o problema.
  // Não espera a rede: a sessão guardada é recuperada em segundo plano.
  Override? gateway;
  Override? syncGateway;
  Override? adminGateway;
  Override? profileGateway;
  if (AppConfig.isConfigured) {
    final supabase = await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseKey,
    );
    gateway = authGatewayProvider.overrideWithValue(
      SupabaseAuthGateway(supabase.client),
    );
    syncGateway = syncGatewayProvider.overrideWithValue(
      SupabaseSyncGateway(supabase.client),
    );
    profileGateway = profileGatewayProvider.overrideWithValue(
      SupabaseProfileGateway(supabase.client),
    );
    adminGateway = adminGatewayProvider.overrideWithValue(
      SupabaseAdminGateway(supabase.client),
    );
  }

  runApp(
    ProviderScope(
      overrides: [?gateway, ?syncGateway, ?adminGateway, ?profileGateway],
      child: const RebelSalesApp(),
    ),
  );
}
