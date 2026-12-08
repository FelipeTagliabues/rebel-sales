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
      expect(
        contrast(c.onSurfaceVariant, c.surfaceContainerHigh),
        greaterThan(4.5),
      );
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
    final store = _MemoryStore()..saved = ThemeMode.light;
    final container = ProviderContainer(
      overrides: [themeModeStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);

    container.read(themeModeProvider);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(themeModeProvider), ThemeMode.light);
  });
}
