import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_palette.dart';
import 'app_text_styles.dart';
import 'app_tokens.dart';

/// Fonte única de estilo do app. As telas só leem `Theme.of(context)`,
/// [AppPalette], [AppSpacing], [AppRadius] e [AppSizes].
abstract final class AppTheme {
  static final dark = _build(
    const ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.darkGold,
      onPrimary: AppColors.darkOnGold,
      primaryContainer: AppColors.darkGoldContainer,
      onPrimaryContainer: AppColors.darkOnGoldContainer,
      secondary: AppColors.darkNeutral,
      onSecondary: AppColors.darkOnNeutral,
      secondaryContainer: AppColors.darkSurfaceHighest,
      onSecondaryContainer: AppColors.darkOnSurface,
      tertiary: AppColors.darkNeutral,
      onTertiary: AppColors.darkOnNeutral,
      error: AppColors.darkError,
      onError: AppColors.darkOnError,
      errorContainer: AppColors.darkErrorContainer,
      onErrorContainer: AppColors.darkOnErrorContainer,
      surface: AppColors.darkSurface,
      onSurface: AppColors.darkOnSurface,
      onSurfaceVariant: AppColors.darkOnSurfaceVariant,
      surfaceContainerLowest: AppColors.darkSurfaceLowest,
      surfaceContainerLow: AppColors.darkSurfaceLow,
      surfaceContainer: AppColors.darkSurfaceContainer,
      surfaceContainerHigh: AppColors.darkSurfaceHigh,
      surfaceContainerHighest: AppColors.darkSurfaceHighest,
      outline: AppColors.darkOutline,
      outlineVariant: AppColors.darkOutlineVariant,
      inverseSurface: AppColors.darkOnSurface,
      onInverseSurface: AppColors.darkOnNeutral,
      inversePrimary: AppColors.lightCopper,
      shadow: AppColors.shadow,
      scrim: AppColors.shadow,
      surfaceTint: AppColors.darkSurface,
    ),
    AppPalette.dark,
  );

  static final light = _build(
    const ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.lightCopper,
      onPrimary: AppColors.lightOnCopper,
      primaryContainer: AppColors.lightCopperContainer,
      onPrimaryContainer: AppColors.lightOnCopperContainer,
      secondary: AppColors.lightNeutral,
      onSecondary: AppColors.lightOnNeutral,
      secondaryContainer: AppColors.lightSurfaceHighest,
      onSecondaryContainer: AppColors.lightOnSurface,
      tertiary: AppColors.lightNeutral,
      onTertiary: AppColors.lightOnNeutral,
      error: AppColors.lightError,
      onError: AppColors.lightOnError,
      errorContainer: AppColors.lightErrorContainer,
      onErrorContainer: AppColors.lightOnErrorContainer,
      surface: AppColors.lightSurface,
      onSurface: AppColors.lightOnSurface,
      onSurfaceVariant: AppColors.lightOnSurfaceVariant,
      surfaceContainerLowest: AppColors.lightSurfaceLowest,
      surfaceContainerLow: AppColors.lightSurfaceLow,
      surfaceContainer: AppColors.lightSurfaceContainer,
      surfaceContainerHigh: AppColors.lightSurfaceHigh,
      surfaceContainerHighest: AppColors.lightSurfaceHighest,
      outline: AppColors.lightOutline,
      outlineVariant: AppColors.lightOutlineVariant,
      inverseSurface: AppColors.lightOnSurface,
      onInverseSurface: AppColors.lightSurface,
      inversePrimary: AppColors.darkGold,
      shadow: AppColors.shadow,
      scrim: AppColors.shadow,
      surfaceTint: AppColors.lightSurface,
    ),
    AppPalette.light,
  );

  static ThemeData _build(ColorScheme colors, AppPalette palette) {
    final text = ThemeData(
      colorScheme: colors,
      textTheme: AppTextStyles.textTheme,
    ).textTheme;
    const buttonShape = RoundedRectangleBorder(borderRadius: AppRadius.medium);
    const buttonSize = Size(AppSizes.minTouch, AppSizes.button);
    const buttonPadding = EdgeInsets.symmetric(horizontal: AppSpacing.lg);
    OutlineInputBorder inputBorder(Color color, [double? width]) =>
        OutlineInputBorder(
          borderRadius: AppRadius.medium,
          borderSide: BorderSide(color: color, width: width ?? AppSizes.border),
        );

    return ThemeData(
      colorScheme: colors,
      textTheme: text,
      scaffoldBackgroundColor: colors.surface,
      extensions: [palette],
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      splashFactory: InkRipple.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: colors.surface,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: colors.surfaceContainer,
        surfaceTintColor: colors.surfaceContainer,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.large,
          side: BorderSide(color: colors.outlineVariant),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: text.labelLarge,
          foregroundColor: colors.onSurface,
          side: BorderSide(color: colors.outline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(AppSizes.minTouch, AppSizes.minTouch),
          shape: buttonShape,
          textStyle: text.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size.square(AppSizes.minTouch),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          minimumSize: const Size(AppSizes.minTouch, AppSizes.minTouch),
          textStyle: text.labelLarge,
          side: BorderSide(color: colors.outline),
          selectedBackgroundColor: colors.primaryContainer,
          selectedForegroundColor: colors.onPrimaryContainer,
          shape: buttonShape,
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: colors.surfaceContainerHigh,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        border: inputBorder(colors.outline),
        enabledBorder: inputBorder(colors.outline),
        focusedBorder: inputBorder(colors.primary, AppSizes.focusBorder),
        errorBorder: inputBorder(colors.error),
        focusedErrorBorder: inputBorder(colors.error, AppSizes.focusBorder),
        disabledBorder: inputBorder(colors.outlineVariant),
        labelStyle: text.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
        // Destaque só no campo focado; preenchido sem foco fica neutro.
        floatingLabelStyle: WidgetStateTextStyle.resolveWith(
          (states) => text.bodyLarge!.copyWith(
            color: states.contains(WidgetState.error)
                ? colors.error
                : states.contains(WidgetState.focused)
                ? colors.primary
                : colors.onSurfaceVariant,
          ),
        ),
        hintStyle: text.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
        helperStyle: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
        errorStyle: text.bodySmall?.copyWith(color: colors.error),
        prefixIconColor: colors.onSurfaceVariant,
        suffixIconColor: colors.onSurfaceVariant,
        helperMaxLines: 3,
        errorMaxLines: 3,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colors.surfaceContainer,
        selectedColor: colors.primaryContainer,
        side: BorderSide(color: colors.outline),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.small),
        labelStyle: text.labelLarge?.copyWith(color: colors.onSurface),
        iconTheme: IconThemeData(
          color: colors.primary,
          size: AppSizes.chipIcon,
        ),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.surfaceContainerLow,
        surfaceTintColor: colors.surfaceContainerLow,
        elevation: 0,
        indicatorColor: colors.primaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? colors.onPrimaryContainer
                : colors.onSurfaceVariant,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelMedium?.copyWith(
            color: states.contains(WidgetState.selected)
                ? colors.primary
                : colors.onSurfaceVariant,
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        // Tom diferente do dos campos, para eles se destacarem.
        backgroundColor: colors.surfaceContainer,
        surfaceTintColor: colors.surfaceContainer,
        showDragHandle: true,
        dragHandleColor: colors.outline,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.lg),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surfaceContainerHigh,
        surfaceTintColor: colors.surfaceContainerHigh,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.large),
        titleTextStyle: text.titleLarge?.copyWith(color: colors.onSurface),
        contentTextStyle: text.bodyLarge?.copyWith(
          color: colors.onSurfaceVariant,
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: colors.surfaceContainerHigh,
        surfaceTintColor: colors.surfaceContainerHigh,
        headerBackgroundColor: colors.surfaceContainerHigh,
        rangePickerBackgroundColor: colors.surface,
        rangePickerHeaderBackgroundColor: colors.surface,
        rangeSelectionBackgroundColor: colors.primaryContainer,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colors.inverseSurface,
        contentTextStyle: text.bodyMedium?.copyWith(
          color: colors.onInverseSurface,
        ),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.medium),
      ),
      dividerTheme: DividerThemeData(
        color: colors.outlineVariant,
        thickness: AppSizes.border,
        space: AppSizes.border,
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        iconColor: colors.onSurfaceVariant,
        titleTextStyle: text.titleMedium?.copyWith(color: colors.onSurface),
        subtitleTextStyle: text.bodyMedium?.copyWith(
          color: colors.onSurfaceVariant,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: colors.primary),
      tooltipTheme: TooltipThemeData(
        textStyle: text.bodySmall?.copyWith(color: colors.onInverseSurface),
        decoration: BoxDecoration(
          color: colors.inverseSurface,
          borderRadius: AppRadius.small,
        ),
      ),
    );
  }
}
