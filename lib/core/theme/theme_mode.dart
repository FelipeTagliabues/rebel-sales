import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// Guarda a escolha de tema num arquivo do app, fora do banco:
/// é preferência do aparelho, não dado de negócio.
class ThemeModeStore {
  const ThemeModeStore();

  Future<File> _file() async {
    final folder = await getApplicationSupportDirectory();
    return File('${folder.path}/theme_mode.txt');
  }

  Future<ThemeMode?> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) return null;
      final name = (await file.readAsString()).trim();
      return ThemeMode.values.where((mode) => mode.name == name).firstOrNull;
    } catch (_) {
      return null; // Sem arquivo legível, vale o padrão.
    }
  }

  Future<void> save(ThemeMode mode) async {
    try {
      await (await _file()).writeAsString(mode.name);
    } catch (_) {
      // Preferência visual: perder a escolha não é grave.
    }
  }
}

final themeModeStoreProvider = Provider<ThemeModeStore>(
  (ref) => const ThemeModeStore(),
);

/// Escuro por padrão; claro é a opção secundária.
class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    _restore();
    return ThemeMode.dark;
  }

  /// Se a pessoa já trocou o tema, a leitura do arquivo não desfaz a troca.
  var _chosen = false;

  Future<void> _restore() async {
    final saved = await ref.read(themeModeStoreProvider).load();
    if (saved != null && ref.mounted && !_chosen) state = saved;
  }

  void toggle() {
    _chosen = true;
    state = state == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    ref.read(themeModeStoreProvider).save(state);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);
