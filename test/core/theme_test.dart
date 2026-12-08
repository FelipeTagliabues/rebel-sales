import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rebel_sales/core/theme/app_palette.dart';
import 'package:rebel_sales/core/theme/app_theme.dart';
import 'package:rebel_sales/core/theme/theme_mode.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final (hi, lo) = la > lb ? (la, lb) : (lb, la);
  return (hi + 0.05) / (lo + 0.05);
}

class _MemoryStore extends ThemeModeStore {
  ThemeMode? saved;

  @override
  Future<ThemeMode?> load() async => saved;

  @override
  Future<void> save(ThemeMode mode) async => saved = mode;
}

void main() {
  for (final (name, theme) in [
    ('escuro', AppTheme.dark),
    ('claro', AppTheme.light),
  ]) {
    test('tema $name tem contraste AA', () {
      final c = theme.colorScheme;
      final p = theme.extension<AppPalette>()!;
      for (final background in [c.surface, c.surfaceContainer]) {
        expect(contrast(c.onSurface, background), greaterThan(4.5));
        expect(contrast(c.onSurfaceVariant, background), greaterThan(4.5));
        expect(contrast(p.price, background), greaterThan(4.5));
        expect(contrast(p.success, background), greaterThan(4.5));
        expect(contrast(c.error, background), greaterThan(4.5));
        // Borda de campo: componente de interface, 3:1.
        expect(contrast(c.outline, background), greaterThan(3));
      }
      expect(contrast(c.onPrimary, c.primary), greaterThan(4.5));
      expect(
        contrast(c.onPrimaryContainer, c.primaryContainer),
        greaterThan(4.5),
      );
      expect(
        contrast(p.onSuccessContainer, p.successContainer),
        greaterThan(4.5),
      );
      expect(contrast(c.onErrorContainer, c.errorContainer), greaterThan(4.5));
      // Rodapé e navegação, campo com foco, aviso e dica.
      for (final background in [
        c.surfaceContainerLow,
        c.surfaceContainerHigh,
      ]) {
        expect(contrast(c.onSurfaceVariant, background), greaterThan(4.5));
        expect(contrast(c.primary, background), greaterThan(4.5));
      }
      expect(contrast(c.primary, c.surface), greaterThan(4.5));
      expect(
        contrast(c.onSurface, c.surfaceContainerHighest),
        greaterThan(4.5),
      );
      expect(contrast(c.onInverseSurface, c.inverseSurface), greaterThan(4.5));
    });
  }

  test('começa escuro, alterna e guarda a escolha', () async {
    final store = _MemoryStore();
    final container = ProviderContainer(
      overrides: [themeModeStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);

    expect(container.read(themeModeProvider), ThemeMode.dark);
    container.read(themeModeProvider.notifier).toggle();
    expect(container.read(themeModeProvider), ThemeMode.light);
    expect(store.saved, ThemeMode.light);
  });

  test('retoma a escolha guardada', () async {
    final load = Completer<ThemeMode?>();
    final store = _SlowStore(load.future);
    final container = ProviderContainer(
      overrides: [themeModeStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);
    final changed = Completer<ThemeMode>();
    container.listen(themeModeProvider, (_, mode) => changed.complete(mode));

    load.complete(ThemeMode.light);

    expect(await changed.future, ThemeMode.light);
  });

  test('tocar antes de terminar a leitura não é desfeito por ela', () async {
    final load = Completer<ThemeMode?>();
    final container = ProviderContainer(
      overrides: [
        themeModeStoreProvider.overrideWithValue(_SlowStore(load.future)),
      ],
    );
    addTearDown(container.dispose);

    container.read(themeModeProvider);
    container.read(themeModeProvider.notifier).toggle(); // escuro → claro
    load.complete(ThemeMode.dark);
    await load.future;
    await pumpEventQueue();

    expect(container.read(themeModeProvider), ThemeMode.light);
  });
}

/// Leitura que só termina quando o teste manda.
class _SlowStore extends ThemeModeStore {
  const _SlowStore(this.loaded);

  final Future<ThemeMode?> loaded;

  @override
  Future<ThemeMode?> load() => loaded;

  @override
  Future<void> save(ThemeMode mode) async {}
}
