import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Colores semánticos de estado (asistencia y justificantes) como
/// [ThemeExtension]. Acceso: `Theme.of(context).extension<AppSemanticColors>()!`.
///
/// REGLA DE ACCESIBILIDAD: el estado NUNCA se comunica solo con color.
/// Siempre debe ir acompañado de ícono + etiqueta de texto (p. ej. check +
/// "Presente"). Los colores de ícono/borde/relleno (naranja, rojo, verde
/// claro) NO cumplen 4.5:1 como texto sobre blanco; por eso el texto de las
/// etiquetas usa [presenteText] o [onStatusText] (azul institucional).
/// Las insignias doradas ([badge], [badgeAlt]) solo se usan sobre #003366.
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({
    required this.presenteText,
    required this.presenteFill,
    required this.retardoAccent,
    required this.faltaAccent,
    required this.onStatusText,
    required this.justificado,
    required this.pendiente,
    required this.aprobado,
    required this.rechazado,
    required this.badge,
    required this.badgeAlt,
  });

  /// Texto "presente" (verde oscuro, contraste >= 4.5:1 sobre blanco).
  final Color presenteText;

  /// Relleno "presente": #4CAF50 al 14 % (ya con alfa).
  final Color presenteFill;

  /// Retardo: ícono/borde naranja (el texto usa [onStatusText]).
  final Color retardoAccent;

  /// Falta: ícono/borde rojo (el texto usa [onStatusText]).
  final Color faltaAccent;

  /// Texto de etiquetas de retardo/falta (azul institucional #003366).
  final Color onStatusText;

  final Color justificado;
  final Color pendiente;
  final Color aprobado;
  final Color rechazado;

  /// Insignias doradas: solo sobre fondo #003366.
  final Color badge;
  final Color badgeAlt;

  static final AppSemanticColors light = AppSemanticColors(
    presenteText: AppColors.successDark,
    presenteFill: AppColors.success.withValues(alpha: 0.14),
    retardoAccent: AppColors.warning,
    faltaAccent: AppColors.dangerRed,
    onStatusText: AppColors.primaryDark,
    justificado: AppColors.accentBlue,
    pendiente: AppColors.warning,
    aprobado: AppColors.successDark,
    rechazado: AppColors.dangerRed,
    badge: AppColors.badgeGold,
    badgeAlt: AppColors.badgeAmber,
  );

  @override
  AppSemanticColors copyWith({
    Color? presenteText,
    Color? presenteFill,
    Color? retardoAccent,
    Color? faltaAccent,
    Color? onStatusText,
    Color? justificado,
    Color? pendiente,
    Color? aprobado,
    Color? rechazado,
    Color? badge,
    Color? badgeAlt,
  }) =>
      AppSemanticColors(
        presenteText: presenteText ?? this.presenteText,
        presenteFill: presenteFill ?? this.presenteFill,
        retardoAccent: retardoAccent ?? this.retardoAccent,
        faltaAccent: faltaAccent ?? this.faltaAccent,
        onStatusText: onStatusText ?? this.onStatusText,
        justificado: justificado ?? this.justificado,
        pendiente: pendiente ?? this.pendiente,
        aprobado: aprobado ?? this.aprobado,
        rechazado: rechazado ?? this.rechazado,
        badge: badge ?? this.badge,
        badgeAlt: badgeAlt ?? this.badgeAlt,
      );

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppSemanticColors(
      presenteText: l(presenteText, other.presenteText),
      presenteFill: l(presenteFill, other.presenteFill),
      retardoAccent: l(retardoAccent, other.retardoAccent),
      faltaAccent: l(faltaAccent, other.faltaAccent),
      onStatusText: l(onStatusText, other.onStatusText),
      justificado: l(justificado, other.justificado),
      pendiente: l(pendiente, other.pendiente),
      aprobado: l(aprobado, other.aprobado),
      rechazado: l(rechazado, other.rechazado),
      badge: l(badge, other.badge),
      badgeAlt: l(badgeAlt, other.badgeAlt),
    );
  }
}
