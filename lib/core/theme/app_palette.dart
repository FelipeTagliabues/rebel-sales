import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Cores que o [ColorScheme] não tem. Leia com `AppPalette.of(context)`.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.price,
    required this.success,
    required this.successContainer,
    required this.onSuccessContainer,
  });

  static const dark = AppPalette(
    price: AppColors.darkGold,
    success: AppColors.darkSuccess,
    successContainer: AppColors.darkSuccessContainer,
    onSuccessContainer: AppColors.darkOnSuccessContainer,
  );

  static const light = AppPalette(
    price: AppColors.lightCopper,
    success: AppColors.lightSuccess,
    successContainer: AppColors.lightSuccessContainer,
    onSuccessContainer: AppColors.lightOnSuccessContainer,
  );

  /// Preços e totais.
  final Color price;

  /// Só para status positivo (enviado, concluído).
  final Color success;
  final Color successContainer;
  final Color onSuccessContainer;

  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>()!;

  @override
  AppPalette copyWith({
    Color? price,
    Color? success,
    Color? successContainer,
    Color? onSuccessContainer,
  }) {
    return AppPalette(
      price: price ?? this.price,
      success: success ?? this.success,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
    );
  }

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    return AppPalette(
      price: Color.lerp(price, other.price, t)!,
      success: Color.lerp(success, other.success, t)!,
      successContainer: Color.lerp(
        successContainer,
        other.successContainer,
        t,
      )!,
      onSuccessContainer: Color.lerp(
        onSuccessContainer,
        other.onSuccessContainer,
        t,
      )!,
    );
  }
}
