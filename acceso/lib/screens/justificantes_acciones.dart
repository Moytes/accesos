import 'package:flutter/material.dart';

import '../models/justificante.dart';
import '../service/api_service.dart';
import '../theme/app_spacing.dart';
import '../ui/ui.dart';

/// Resultado de una acción de revisión/dictamen.
enum AccionResultado { exito, encolado, error }

void mostrarAviso(BuildContext context, String texto, {bool error = false}) {
  final scheme = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(texto),
      backgroundColor: error ? scheme.error : null,
    ),
  );
}

/// Diálogo de revisión del tutor: devuelve el comentario o null si cancela.
/// Al rechazar el motivo es obligatorio.
Future<String?> pedirComentarioTutor(
  BuildContext context, {
  required String alumno,
  required bool aprobar,
}) {
  final ctrl = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) {
      String? error;
      return StatefulBuilder(
        builder: (ctx, setDlg) => AppDialog(
          title: aprobar ? 'Aprobar justificante' : 'Rechazar justificante',
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Alumno: $alumno',
                  style: Theme.of(ctx).textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                label: aprobar
                    ? 'Observaciones (opcional)'
                    : 'Motivo de rechazo (obligatorio)',
                controller: ctrl,
                maxLines: 3,
                errorText: error,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final texto = ctrl.text.trim();
                if (!aprobar && texto.isEmpty) {
                  setDlg(() => error = 'Indica el motivo del rechazo.');
                  return;
                }
                Navigator.pop(ctx, texto);
              },
              child: Text(aprobar ? 'Aprobar' : 'Rechazar'),
            ),
          ],
        ),
      );
    },
  );
}

/// Revisión del tutor (con diálogo). Devuelve null si el tutor canceló.
Future<AccionResultado?> revisarComoTutor(
  BuildContext context, {
  required ApiService api,
  required Justificante justificante,
  required String tutorId,
  required bool aprobar,
}) async {
  final comentario = await pedirComentarioTutor(
    context,
    alumno: justificante.nombreMostrar,
    aprobar: aprobar,
  );
  if (comentario == null || !context.mounted) return null;

  final r = await api.revisarJustificanteResult(
    justificanteId: justificante.id,
    tutorId: tutorId,
    nuevoEstado: aprobar ? 'aprobado' : 'rechazado',
    comentario: comentario,
  );
  if (!context.mounted) return null;

  if (r.isSuccess) {
    mostrarAviso(
        context,
        aprobar
            ? 'Justificante aprobado y notificado.'
            : 'Justificante rechazado.');
    return AccionResultado.exito;
  }
  if (r.isPending) {
    // Encolado: NO es un éxito, queda "Pendiente de envío".
    mostrarAviso(context,
        'Pendiente de envío: la revisión se enviará al recuperar conexión.');
    return AccionResultado.encolado;
  }
  // 403 sin permiso / 409 ya revisado / 422 inválido: mensaje del backend.
  mostrarAviso(context, r.userMessage, error: true);
  // Un conflicto (ya revisado) pide recargar.
  return r.isConflict ? AccionResultado.exito : AccionResultado.error;
}

/// Comentario docente (opcional): devuelve el texto o null si cancela.
Future<String?> pedirComentarioDocente(
    BuildContext context, bool aceptar) async {
  final ctrl = TextEditingController();
  final ok = await AppDialog.show<bool>(
    context,
    title: aceptar ? 'Aplicar justificación' : 'No aplicar justificación',
    content: AppTextField(
      label: 'Comentario docente (opcional)',
      controller: ctrl,
      maxLines: 3,
    ),
    actions: [
      Builder(
        builder: (ctx) => TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancelar'),
        ),
      ),
      Builder(
        builder: (ctx) => FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(aceptar ? 'Aplicar' : 'Rechazar'),
        ),
      ),
    ],
  );
  final texto = ctrl.text.trim();
  // Sin dispose(): la ruta del diálogo aún se anima al cerrar.
  return ok == true ? texto : null;
}

/// Dictamen de una sesión. Devuelve null si el profesor canceló.
Future<AccionResultado?> dictaminarSesion(
  BuildContext context, {
  required ApiService api,
  required JustificanteSesion sesion,
  required bool aceptar,
}) async {
  final comentario = await pedirComentarioDocente(context, aceptar);
  if (comentario == null || !context.mounted) return null;

  final r = await api.dictaminarDetalleJustificanteResult(
    detalleId: sesion.id,
    estadoProfesor: aceptar ? kSesionAplicada : kSesionRechazada,
    comentario: comentario,
  );
  if (!context.mounted) return null;

  if (r.isSuccess || r.isPending) {
    final queued = r.isPending;
    mostrarAviso(
      context,
      queued
          ? 'Pendiente de envío: el dictamen se enviará al conectarse.'
          : (aceptar
              ? 'Asistencia marcada como justificada.'
              : 'Sesión rechazada.'),
    );
    return queued ? AccionResultado.encolado : AccionResultado.exito;
  }
  mostrarAviso(context, r.userMessage, error: true);
  return AccionResultado.error;
}

/// Aplica/rechaza todas las sesiones pendientes indicadas (las del profesor).
/// Usa los `clase_id` y fechas de ESAS sesiones. Null si cancela.
Future<AccionResultado?> dictaminarTodas(
  BuildContext context, {
  required ApiService api,
  required Justificante justificante,
  required List<JustificanteSesion> pendientes,
  required bool aceptar,
}) async {
  final comentario = await pedirComentarioDocente(context, aceptar);
  if (comentario == null || !context.mounted) return null;

  // Agrupa por clase. Si todas las clases comparten las mismas fechas basta
  // una llamada (producto clases x fechas exacto); si no, una por clase para
  // no tocar sesiones que no están en la lista.
  final porClase = <String, Set<String>>{};
  for (final s in pendientes) {
    if (s.claseId.isEmpty) continue;
    porClase.putIfAbsent(s.claseId, () => <String>{});
    if (s.fechaFalta.isNotEmpty) porClase[s.claseId]!.add(s.fechaFalta);
  }
  final fechasUnicas =
      porClase.values.map((f) => (f.toList()..sort()).join(','));
  final lotes = <({List<String> claseIds, List<String> fechas})>[];
  if (fechasUnicas.toSet().length <= 1) {
    lotes.add((
      claseIds: porClase.keys.toList(),
      fechas: porClase.values.isEmpty
          ? <String>[]
          : (porClase.values.first.toList()..sort()),
    ));
  } else {
    for (final e in porClase.entries) {
      lotes.add((claseIds: [e.key], fechas: e.value.toList()..sort()));
    }
  }

  var queued = false;
  for (final lote in lotes) {
    final r = await api.aplicarJustificanteGeneralResult(
      justificanteId: justificante.id,
      userId: justificante.userId,
      claseIds: lote.claseIds,
      fechas: lote.fechas,
      aceptado: aceptar,
      comentario: comentario,
    );
    if (!context.mounted) return null;
    if (r.isPending) {
      queued = true;
    } else if (!r.isSuccess) {
      mostrarAviso(context, r.userMessage, error: true);
      return AccionResultado.error;
    }
  }

  mostrarAviso(
    context,
    queued
        ? 'Pendiente de envío: el dictamen se aplicará al reconectar.'
        : (aceptar
            ? 'Justificación aplicada a la asistencia.'
            : 'Justificación marcada como no aceptada.'),
  );
  return queued ? AccionResultado.encolado : AccionResultado.exito;
}
