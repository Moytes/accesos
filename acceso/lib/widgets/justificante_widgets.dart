import 'package:flutter/material.dart';

import '../models/justificante.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/date_format.dart';
import '../ui/ui.dart';

AppSemanticColors _sem(BuildContext c) =>
    Theme.of(c).extension<AppSemanticColors>() ?? AppSemanticColors.light;

JustificanteEstado estadoTutorDe(String e) => switch (e.toLowerCase()) {
      'aprobado' => JustificanteEstado.aprobado,
      'rechazado' => JustificanteEstado.rechazado,
      _ => JustificanteEstado.pendiente,
    };

/// Chip del estado de revisión del tutor.
Widget chipEstadoTutor(BuildContext context, String estadoTutor) =>
    StatusChip.justificanteOf(context, estadoTutorDe(estadoTutor));

/// Chip del dictamen del profesor para una sesión.
Widget chipEstadoSesion(BuildContext context, JustificanteSesion s) {
  final sem = _sem(context);
  if (s.aplicada) {
    return StatusChip.custom(
      label: 'Aplicada',
      icon: Icons.check_circle,
      accent: sem.aprobado,
      textColor: sem.aprobado,
      fill: sem.presenteFill,
    );
  }
  if (s.rechazada) {
    return StatusChip.custom(
      label: 'Rechazada',
      icon: Icons.cancel,
      accent: sem.rechazado,
      textColor: sem.onStatusText,
    );
  }
  return StatusChip.custom(
    label: 'Por dictaminar',
    icon: Icons.hourglass_top,
    accent: sem.pendiente,
    textColor: sem.onStatusText,
  );
}

/// Chip del estado global (tutor + dictamen de profesores) para el alumno.
Widget chipEstadoGeneral(BuildContext context, Justificante j) {
  final sem = _sem(context);
  StatusChip pend(String label, IconData icon) => StatusChip.custom(
        label: label,
        icon: icon,
        accent: sem.pendiente,
        textColor: sem.onStatusText,
      );
  switch (j.fase) {
    case FaseJustificante.revisionTutor:
      return pend('En revisión de Tutoría', Icons.hourglass_top);
    case FaseJustificante.rechazadoTutor:
    case FaseJustificante.rechazado:
      if (j.fase == FaseJustificante.rechazado) {
        return StatusChip.custom(
          label: 'No aprobado',
          icon: Icons.cancel,
          accent: sem.rechazado,
          textColor: sem.onStatusText,
        );
      }
      return StatusChip.justificanteOf(context, JustificanteEstado.rechazado);
    case FaseJustificante.aprobadoTutor:
      return pend('Aprobado por Tutoría', Icons.how_to_reg);
    case FaseJustificante.enDictamen:
      return pend(
          'Aprobado en ${j.aplicadas} de ${j.totalSesiones} '
          '${j.totalSesiones == 1 || j.materiasDistintas.length != j.totalSesiones ? (j.totalSesiones == 1 ? 'materia' : 'sesiones') : 'materias'}',
          Icons.pending_actions);
    case FaseJustificante.justificado:
      return StatusChip.custom(
        label: 'Justificado',
        icon: Icons.check_circle,
        accent: sem.aprobado,
        textColor: sem.aprobado,
        fill: sem.presenteFill,
      );
    case FaseJustificante.dictamenParcial:
      return pend('Aprobado parcialmente', Icons.rule);
  }
}

/// Avatar con las iniciales del alumno.
class AlumnoAvatar extends StatelessWidget {
  const AlumnoAvatar(this.justificante, {super.key, this.radius = 22});

  final Justificante justificante;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: radius,
        backgroundColor: scheme.primary,
        child: Text(
          justificante.iniciales,
          style: TextStyle(
              color: scheme.onPrimary,
              fontWeight: FontWeight.w600,
              fontSize: radius * 0.75),
          textScaler: TextScaler.noScaling,
        ),
      ),
    );
  }
}

/// Una sesión (materia · grupo [· fecha]) con su estado y, opcionalmente,
/// las acciones de dictamen del profesor.
class SesionTile extends StatelessWidget {
  const SesionTile({
    super.key,
    required this.sesion,
    this.mostrarFecha = false,
    this.mostrarEstado = true,
    this.onRechazar,
    this.onAplicar,
  });

  final JustificanteSesion sesion;

  /// Incluye la fecha legible en el título ("Móviles · TI-401 · 20 nov 2026").
  final bool mostrarFecha;

  /// Muestra el chip de estado del profesor.
  final bool mostrarEstado;

  /// Acciones de dictamen (solo se muestran si la sesión está pendiente).
  final VoidCallback? onRechazar;
  final VoidCallback? onAplicar;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final f = sesion.fecha;
    final titulo = [
      if (sesion.etiqueta.isNotEmpty) sesion.etiqueta else 'Sesión',
      if (mostrarFecha && f != null) fechaMes(f),
    ].join(' · ');
    final acciones =
        sesion.pendiente && onAplicar != null && onRechazar != null;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: t.labelLarge),
          if (mostrarEstado) ...[
            const SizedBox(height: AppSpacing.xxs),
            chipEstadoSesion(context, sesion),
          ],
          if ((sesion.profesorComentario ?? '').isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text('Profesor: ${sesion.profesorComentario}',
                style: t.bodySmall?.copyWith(fontStyle: FontStyle.italic)),
          ],
          if (acciones) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child:
                      SecondaryButton(label: 'Rechazar', onPressed: onRechazar),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: PrimaryButton(
                      label: 'Aplicar justificación', onPressed: onAplicar),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
