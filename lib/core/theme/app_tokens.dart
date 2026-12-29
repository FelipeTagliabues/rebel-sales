import 'package:material_ui/material_ui.dart';

/// Escala de espaços, múltiplos de 4. Margem lateral das telas: [md].
abstract final class AppSpacing {
  static const double unit = 4;
  static const double xxs = unit; // 4
  static const double xs = 2 * unit; // 8
  static const double sm = 3 * unit; // 12
  static const double md = 4 * unit; // 16
  static const double lg = 6 * unit; // 24
  static const double xl = 8 * unit; // 32
}

abstract final class AppRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;

  static const small = BorderRadius.all(Radius.circular(sm));
  static const medium = BorderRadius.all(Radius.circular(md));
  static const large = BorderRadius.all(Radius.circular(lg));
}

abstract final class AppSizes {
  /// Alvo de toque mínimo (Android).
  static const double minTouch = 48;

  /// Altura do botão principal.
  static const double button = 52;

  static const double productImage = 64;
  static const double emptyIcon = 48;
  static const double statusIcon = 16;
  static const double chipIcon = 18;
  static const double border = 1;
  static const double activeBorder = 1.5;
  static const double focusBorder = 2;

  /// Largura máxima do conteúdo em telas largas.
  static const double maxContentWidth = 640;

  /// Largura máxima na área da administradora (computador).
  static const double maxAdminWidth = 1200;

  /// Foto de perfil no cabeçalho e na lista da equipe.
  static const double avatar = 40;
  static const double avatarLarge = 96;

  /// Abaixo disso, campos lado a lado viram coluna.
  static const double twoFieldsMinWidth = 360;
}
