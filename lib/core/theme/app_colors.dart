import 'package:material_ui/material_ui.dart';

/// Únicas cores literais do app. As telas leem do tema, nunca daqui.
/// Contrastes medidos em `docs/design.md`, seção 3.
abstract final class AppColors {
  // Escuro (padrão).
  static const darkSurface = Color(0xFF0E0E10);
  static const darkSurfaceLowest = Color(0xFF0A0A0B);
  static const darkSurfaceLow = Color(0xFF131315);
  static const darkSurfaceContainer = Color(0xFF17171A);
  static const darkSurfaceHigh = Color(0xFF1F1F23);
  static const darkSurfaceHighest = Color(0xFF2A2A2F);
  static const darkOnSurface = Color(0xFFF2EFEA);
  static const darkOnSurfaceVariant = Color(0xFFA9A6A0);
  static const darkOutline = Color(0xFF77737C);
  static const darkOutlineVariant = Color(0xFF2E2E34);
  static const darkGold = Color(0xFFD9A441);
  static const darkOnGold = Color(0xFF1C1405);
  static const darkGoldContainer = Color(0xFF3A2A0E);
  static const darkOnGoldContainer = Color(0xFFF3D08A);
  static const darkNeutral = Color(0xFFC9C4BC);
  static const darkOnNeutral = Color(0xFF1B1A17);
  static const darkError = Color(0xFFF2867C);
  static const darkOnError = Color(0xFF3B0A06);
  static const darkErrorContainer = Color(0xFF3B1512);
  static const darkOnErrorContainer = Color(0xFFFFD9D4);
  static const darkSuccess = Color(0xFF5CC98A);
  static const darkSuccessContainer = Color(0xFF12301F);
  static const darkOnSuccessContainer = Color(0xFF8FE3B0);

  // Claro (secundário).
  static const lightSurface = Color(0xFFF6F4EF);
  static const lightSurfaceLowest = Color(0xFFFFFFFF);
  static const lightSurfaceLow = Color(0xFFFBFAF7);
  static const lightSurfaceContainer = Color(0xFFFFFFFF);
  static const lightSurfaceHigh = Color(0xFFEFECE5);
  static const lightSurfaceHighest = Color(0xFFE7E3DA);
  static const lightOnSurface = Color(0xFF1B1A17);
  static const lightOnSurfaceVariant = Color(0xFF5A564E);
  static const lightOutline = Color(0xFF8A8478);
  static const lightOutlineVariant = Color(0xFFDDD8CE);
  static const lightCopper = Color(0xFF8A5A0B);
  static const lightOnCopper = Color(0xFFFFFFFF);
  static const lightCopperContainer = Color(0xFFF7E3BC);
  static const lightOnCopperContainer = Color(0xFF3A2600);
  static const lightNeutral = Color(0xFF5A564E);
  static const lightOnNeutral = Color(0xFFFFFFFF);
  static const lightError = Color(0xFFB3261E);
  static const lightOnError = Color(0xFFFFFFFF);
  static const lightErrorContainer = Color(0xFFF9DEDC);
  static const lightOnErrorContainer = Color(0xFF410E0B);
  static const lightSuccess = Color(0xFF1F7A47);
  static const lightSuccessContainer = Color(0xFFD7F0E0);
  static const lightOnSuccessContainer = Color(0xFF0F5130);

  static const shadow = Color(0xFF000000);
}
