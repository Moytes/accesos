import 'package:flutter/widgets.dart';

/// Clases de tamaño de ventana (Material 3): compact <600, medium 600-839,
/// expanded 840-1199, large >= 1200 (ancho lógico).
enum WindowSizeClass {
  compact,
  medium,
  expanded,
  large;

  static WindowSizeClass fromWidth(double width) {
    if (width < 600) return WindowSizeClass.compact;
    if (width < 840) return WindowSizeClass.medium;
    if (width < 1200) return WindowSizeClass.expanded;
    return WindowSizeClass.large;
  }

  /// Usa `MediaQuery.sizeOf` (solo se reconstruye si cambia el tamaño).
  static WindowSizeClass of(BuildContext context) =>
      fromWidth(MediaQuery.sizeOf(context).width);

  bool get isCompact => this == WindowSizeClass.compact;

  /// Desde medium se navega con NavigationRail.
  bool get usesRail => this != WindowSizeClass.compact;
}
