import 'package:flutter/material.dart';
import '../theme/app_semantic_colors.dart';

enum AsistenciaEstado { presente, retardo, falta, justificado }

enum JustificanteEstado { pendiente, aprobado, rechazado }

/// Nivel de asistencia por materia: >= 90 excelente, 80-89 atención, < 80 riesgo.
enum NivelAsistencia {
  excelente,
  atencion,
  riesgo;

  static NivelAsistencia fromPorcentaje(num pct) => pct >= 90
      ? NivelAsistencia.excelente
      : (pct >= 80 ? NivelAsistencia.atencion : NivelAsistencia.riesgo);
}

enum CitaEstado {
  agendada,
  completada,
  cancelada,
  noAsistio;

  /// Valor del backend: `no_asistio`.
  static CitaEstado? parse(String? raw) => switch (raw?.trim().toLowerCase()) {
        'agendada' => CitaEstado.agendada,
        'completada' => CitaEstado.completada,
        'cancelada' => CitaEstado.cancelada,
        'no_asistio' => CitaEstado.noAsistio,
        _ => null,
      };
}

/// Insignia de estado: SIEMPRE ícono + etiqueta (nunca solo color).
/// El color del ícono/borde viene de [AppSemanticColors]; el texto usa un color
/// con contraste >= 4.5:1 (azul #003366 o verde oscuro).
class StatusChip extends StatelessWidget {
  const StatusChip._({
    super.key,
    required this.label,
    required this.icon,
    required this.accent,
    required this.textColor,
    this.fill,
  });

  factory StatusChip.asistencia(AsistenciaEstado e,
      {Key? key, required AppSemanticColors colors}) {
    return switch (e) {
      AsistenciaEstado.presente => StatusChip._(
          key: key,
          label: 'Presente',
          icon: Icons.check_circle,
          accent: colors.presenteText,
          textColor: colors.presenteText,
          fill: colors.presenteFill),
      AsistenciaEstado.retardo => StatusChip._(
          key: key,
          label: 'Retardo',
          icon: Icons.schedule,
          accent: colors.retardoAccent,
          textColor: colors.onStatusText),
      AsistenciaEstado.falta => StatusChip._(
          key: key,
          label: 'Falta',
          icon: Icons.cancel,
          accent: colors.faltaAccent,
          textColor: colors.onStatusText),
      AsistenciaEstado.justificado => StatusChip._(
          key: key,
          label: 'Justificado',
          icon: Icons.assignment_turned_in,
          accent: colors.justificado,
          textColor: colors.onStatusText),
    };
  }

  factory StatusChip.justificante(JustificanteEstado e,
      {Key? key, required AppSemanticColors colors}) {
    return switch (e) {
      JustificanteEstado.pendiente => StatusChip._(
          key: key,
          label: 'Pendiente',
          icon: Icons.hourglass_top,
          accent: colors.pendiente,
          textColor: colors.onStatusText),
      JustificanteEstado.aprobado => StatusChip._(
          key: key,
          label: 'Aprobado',
          icon: Icons.check_circle,
          accent: colors.aprobado,
          textColor: colors.aprobado,
          fill: colors.presenteFill),
      JustificanteEstado.rechazado => StatusChip._(
          key: key,
          label: 'Rechazado',
          icon: Icons.cancel,
          accent: colors.rechazado,
          textColor: colors.onStatusText),
    };
  }

  factory StatusChip.cita(CitaEstado e,
      {Key? key, required AppSemanticColors colors}) {
    return switch (e) {
      CitaEstado.agendada => StatusChip._(
          key: key,
          label: 'Agendada',
          icon: Icons.event,
          accent: colors.justificado,
          textColor: colors.onStatusText),
      CitaEstado.completada => StatusChip._(
          key: key,
          label: 'Completada',
          icon: Icons.check_circle,
          accent: colors.aprobado,
          textColor: colors.aprobado,
          fill: colors.presenteFill),
      CitaEstado.cancelada => StatusChip._(
          key: key,
          label: 'Cancelada',
          icon: Icons.cancel,
          accent: colors.rechazado,
          textColor: colors.onStatusText),
      CitaEstado.noAsistio => StatusChip._(
          key: key,
          label: 'No asistió',
          icon: Icons.person_off,
          accent: colors.pendiente,
          textColor: colors.onStatusText),
    };
  }

  /// Insignia genérica (ícono + etiqueta) para estados propios de una pantalla.
  factory StatusChip.custom({
    Key? key,
    required String label,
    required IconData icon,
    required Color accent,
    required Color textColor,
    Color? fill,
  }) =>
      StatusChip._(
        key: key,
        label: label,
        icon: icon,
        accent: accent,
        textColor: textColor,
        fill: fill,
      );

  factory StatusChip.nivel(NivelAsistencia n,
      {Key? key, required AppSemanticColors colors}) {
    return switch (n) {
      NivelAsistencia.excelente => StatusChip._(
          key: key,
          label: 'Excelente',
          icon: Icons.check_circle,
          accent: colors.presenteText,
          textColor: colors.presenteText,
          fill: colors.presenteFill),
      NivelAsistencia.atencion => StatusChip._(
          key: key,
          label: 'Atención',
          icon: Icons.warning_amber_rounded,
          accent: colors.retardoAccent,
          textColor: colors.onStatusText),
      NivelAsistencia.riesgo => StatusChip._(
          key: key,
          label: 'En riesgo',
          icon: Icons.error,
          accent: colors.faltaAccent,
          textColor: colors.onStatusText),
    };
  }

  static Widget nivelOf(BuildContext context, NivelAsistencia n) =>
      StatusChip.nivel(n, colors: _of(context));

  /// Variantes que toman los colores del tema actual.
  static Widget asistenciaOf(BuildContext context, AsistenciaEstado e) =>
      StatusChip.asistencia(e, colors: _of(context));
  static Widget justificanteOf(BuildContext context, JustificanteEstado e) =>
      StatusChip.justificante(e, colors: _of(context));
  static Widget citaOf(BuildContext context, CitaEstado e) =>
      StatusChip.cita(e, colors: _of(context));

  static AppSemanticColors _of(BuildContext context) =>
      Theme.of(context).extension<AppSemanticColors>() ??
      AppSemanticColors.light;

  final String label;
  final IconData icon;
  final Color accent;
  final Color textColor;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Estado: $label',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: fill ?? Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: accent, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: accent),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: textColor,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
