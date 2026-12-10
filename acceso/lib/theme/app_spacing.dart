/// Tokens de espaciado, radios y anchos máximos de Control+.
class AppSpacing {
  AppSpacing._();

  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
}

class AppRadius {
  AppRadius._();

  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 28;
}

class AppLayout {
  AppLayout._();

  /// Ancho máximo del contenido en pantallas anchas (tablet/escritorio).
  static const double maxContentWidth = 840;

  /// Ancho máximo de formularios.
  static const double maxFormWidth = 560;

  /// Alto mínimo de objetivos táctiles (botones).
  static const double minTouchTarget = 48;
}
