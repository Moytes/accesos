import 'package:flutter/material.dart';

import '../models/justificante.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/date_format.dart';

/// Construye el mapa `clase_id -> nombre del docente` a partir de listas del
/// API. [idKeys] y [nombreKeys] indican las claves a probar en cada elemento.
Map<String, String> docentesPorClaseDe(
  Iterable<Map<dynamic, dynamic>> items, {
  List<String> idKeys = const ['clase_id', 'id'],
  List<String> nombreKeys = const ['profesor_nombre', 'docente'],
}) {
  final out = <String, String>{};
  for (final m in items) {
    String pick(List<String> keys) {
      for (final k in keys) {
        final v = m[k]?.toString().trim() ?? '';
        if (v.isNotEmpty) return v;
      }
      return '';
    }

    final id = pick(idKeys);
    final nombre = pick(nombreKeys);
    if (id.isNotEmpty && nombre.isNotEmpty) out.putIfAbsent(id, () => nombre);
  }
  return out;
}

/// Sección "Dictamen por materia": qué materias ya aprobó/rechazó su profesor
/// y cuáles faltan. Una misma materia con varias fechas se agrupa en una fila.
class DictamenPorMateria extends StatelessWidget {
  const DictamenPorMateria({
    super.key,
    required this.justificante,
    this.docentesPorClase = const {},
    this.vistaAlumno = false,
  });

  final Justificante justificante;

  /// `clase_id -> nombre del docente` (opcional; si falta no se muestra).
  final Map<String, String> docentesPorClase;

  /// true: lenguaje simple para el alumno (sin la palabra "dictamen").
  final bool vistaAlumno;

  @override
  Widget build(BuildContext context) {
    final j = justificante;
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;

    if (j.sesiones.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _titulo(context),
          Text('Este justificante no tiene materias registradas.',
              style: t.bodyMedium),
        ],
      );
    }

    if (!j.tutorAprobado) {
      final rechazado = j.tutorRechazado;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _titulo(context),
          Semantics(
            container: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Icon(rechazado ? Icons.cancel : Icons.hourglass_top,
                      size: 20,
                      color: rechazado ? sem.rechazado : sem.pendiente),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    rechazado
                        ? 'Rechazado por Tutoría: no se envió a los profesores'
                        : 'En espera de la revisión del tutor',
                    style: t.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
          if (!rechazado) ...[
            const SizedBox(height: AppSpacing.xs),
            // Materias incluidas (sin estados de profesor).
            for (final fila in _filas(j.sesiones))
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                child: Text(
                  '${fila.etiqueta}${fila.fechasTexto.isEmpty ? '' : ' · ${fila.fechasTexto}'}',
                  style: t.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
          ],
        ],
      );
    }

    final total = j.totalSesiones;
    final hechas = j.dictaminadas;
    final String progresoTxt;
    final String resumen;
    final double valor;
    if (vistaAlumno) {
      final n = j.aplicadas;
      progresoTxt = total == 1 || j.materiasDistintas.length != total
          ? '$n de $total ${total == 1 ? 'materia ya aprobó' : 'sesiones ya aprobadas'} tu justificante'
          : '$n de $total materias ya aprobaron tu justificante';
      String nombres(bool Function(JustificanteSesion) f) => {
            for (final s in j.sesiones)
              if (f(s)) s.materia.isEmpty ? 'Materia' : s.materia
          }.join(', ');
      resumen = [
        if (j.pendientes > 0)
          'Falta que aprueben: ${nombres((s) => s.pendiente)}',
        if (j.rechazadas > 0) 'No aprobaron: ${nombres((s) => s.rechazada)}',
      ].join('. ');
      valor = total == 0 ? 0 : n / total;
    } else {
      final partes = [
        if (j.aplicadas > 0)
          '${j.aplicadas} ${j.aplicadas == 1 ? 'aprobada' : 'aprobadas'}',
        if (j.pendientes > 0) '${j.pendientes} por dictaminar',
        if (j.rechazadas > 0)
          '${j.rechazadas} ${j.rechazadas == 1 ? 'rechazada' : 'rechazadas'}',
      ];
      resumen = partes.join(' · ');
      progresoTxt = _progresoTexto(j);
      valor = total == 0 ? 0 : hechas / total;
    }

    Widget grupo(String titulo, IconData icono, Color color,
        List<JustificanteSesion> ses) {
      if (ses.isEmpty) return const SizedBox.shrink();
      final filas = _filas(ses);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(
                top: AppSpacing.xs, bottom: AppSpacing.xxs),
            child: Semantics(
              header: true,
              child: Row(
                children: [
                  ExcludeSemantics(child: Icon(icono, size: 18, color: color)),
                  const SizedBox(width: AppSpacing.xxs),
                  Expanded(
                    child: Text('$titulo (${ses.length})', style: t.titleSmall),
                  ),
                ],
              ),
            ),
          ),
          for (final f in filas)
            _FilaMateria(
              fila: f,
              color: color,
              docente: docentesPorClase[f.claseId],
              vistaAlumno: vistaAlumno,
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _titulo(context),
        Semantics(
          container: true,
          label: resumen.isEmpty ? progresoTxt : '$progresoTxt. $resumen',
          child: ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(progresoTxt, style: t.titleSmall),
                const SizedBox(height: AppSpacing.xxs),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: LinearProgressIndicator(
                    value: valor,
                    minHeight: 8,
                    color: sem.aprobado,
                    backgroundColor: scheme.surfaceContainerHighest,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                if (resumen.isNotEmpty)
                  Text(resumen,
                      style: t.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant)),
              ],
            ),
          ),
        ),
        grupo(
            vistaAlumno
                ? 'Ya aprobaron tu justificante'
                : 'Aprobadas por el profesor',
            Icons.check_circle,
            sem.aprobado,
            j.sesiones.where((s) => s.aplicada).toList()),
        grupo(
            vistaAlumno ? 'Falta por aprobar' : 'Por dictaminar',
            Icons.hourglass_top,
            sem.pendiente,
            j.sesiones.where((s) => s.pendiente).toList()),
        grupo(
            vistaAlumno ? 'No aprobaron tu justificante' : 'Rechazadas',
            Icons.cancel,
            sem.rechazado,
            j.sesiones.where((s) => s.rechazada).toList()),
      ],
    );
  }

  static String _progresoTexto(Justificante j) {
    final unidad =
        j.materiasDistintas.length == j.totalSesiones ? 'materias' : 'sesiones';
    return '${j.dictaminadas} de ${j.totalSesiones} $unidad dictaminadas';
  }

  Widget _titulo(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Semantics(
          header: true,
          child: Text(
              vistaAlumno ? 'Estado por materia' : 'Dictamen por materia',
              style: Theme.of(context).textTheme.titleMedium),
        ),
      );
}

/// Sesiones de una misma materia (y grupo) dentro de un bloque.
class _Fila {
  _Fila(this.claseId, this.materia, this.grupo);

  final String claseId;
  final String materia;
  final String grupo;
  final List<JustificanteSesion> sesiones = [];

  String get etiqueta => [
        if (materia.isNotEmpty) materia else 'Materia',
        if (grupo.isNotEmpty) grupo,
      ].join(' · ');

  String get fechasTexto => sesiones
      .map((s) => s.fecha != null ? fechaConDia(s.fecha!) : s.fechaFalta)
      .where((e) => e.isNotEmpty)
      .join(', ');
}

List<_Fila> _filas(List<JustificanteSesion> ses) {
  final map = <String, _Fila>{};
  for (final s in ses) {
    final key = '${s.claseId}|${s.materia}|${s.grupo}';
    map
        .putIfAbsent(key, () => _Fila(s.claseId, s.materia, s.grupo))
        .sesiones
        .add(s);
  }
  for (final f in map.values) {
    f.sesiones.sort((a, b) => a.fechaFalta.compareTo(b.fechaFalta));
  }
  return map.values.toList();
}

String _fechaCap(JustificanteSesion s) {
  final f = s.fecha;
  return f == null ? s.fechaFalta : fechaConDiaCap(f);
}

String _dictaminadaEl(JustificanteSesion s) {
  final d = s.fechaRevisionProfesor;
  return d == null
      ? 'Dictaminada'
      : 'Dictaminada el ${fechaCorta(d)} a las ${horaCorta(d)}';
}

class _FilaMateria extends StatelessWidget {
  const _FilaMateria({
    required this.fila,
    required this.color,
    this.docente,
    this.vistaAlumno = false,
  });

  final _Fila fila;
  final Color color;
  final String? docente;
  final bool vistaAlumno;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final primera = fila.sesiones.first;
    final estado = primera.aplicada
        ? 'aprobada por el profesor'
        : primera.rechazada
            ? 'rechazada'
            : 'por dictaminar';
    final nombreDocente = (docente ?? '').trim();
    final mat = fila.materia.isEmpty ? 'Materia' : fila.materia;
    final tituloFila = !vistaAlumno
        ? fila.etiqueta
        : primera.aplicada
            ? '$mat aprobó tu justificante'
            : primera.rechazada
                ? '$mat no aprobó tu justificante'
                : '$mat: falta que el docente lo apruebe';
    String revisadaEl(JustificanteSesion s) {
      if (!vistaAlumno) return _dictaminadaEl(s);
      final d = s.fechaRevisionProfesor;
      final verbo = s.aplicada ? 'Aprobado' : 'Revisado';
      return d == null
          ? verbo
          : '$verbo el ${fechaCorta(d)} a las ${horaCorta(d)}';
    }

    final semantica = [
      if (vistaAlumno) tituloFila else mat,
      if (fila.grupo.isNotEmpty) fila.grupo,
      fila.sesiones
          .map((s) => s.fecha != null
              ? fechaConDia(s.fecha!).split(' ').skip(1).join(' ')
              : s.fechaFalta)
          .join(' y '),
      if (!vistaAlumno) estado,
      if (nombreDocente.isNotEmpty) 'Docente: $nombreDocente',
      for (final s in fila.sesiones)
        if (s.dictaminada) revisadaEl(s),
      for (final s in fila.sesiones)
        if ((s.profesorComentario ?? '').isNotEmpty)
          'Comentario: ${s.profesorComentario}',
    ].join(', ');

    return Semantics(
      container: true,
      label: semantica,
      child: ExcludeSemantics(
        child: Container(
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
              Text(tituloFila, style: t.labelLarge),
              if (vistaAlumno && fila.grupo.isNotEmpty)
                Text('Grupo: ${fila.grupo}',
                    style:
                        t.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
              if (nombreDocente.isNotEmpty)
                Text('Docente: $nombreDocente',
                    style:
                        t.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
              for (final s in fila.sesiones) ...[
                const SizedBox(height: AppSpacing.xs),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                        s.aplicada
                            ? Icons.check_circle
                            : s.rechazada
                                ? Icons.cancel
                                : Icons.hourglass_top,
                        size: 16,
                        color: color),
                    const SizedBox(width: AppSpacing.xxs),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_fechaCap(s), style: t.bodyMedium),
                          if (s.dictaminada)
                            Text(revisadaEl(s),
                                style: t.bodySmall
                                    ?.copyWith(color: scheme.onSurfaceVariant))
                          else if (!vistaAlumno)
                            Text('Esperando dictamen del docente',
                                style: t.bodySmall
                                    ?.copyWith(color: scheme.onSurfaceVariant)),
                          if ((s.profesorComentario ?? '').isNotEmpty)
                            Text(
                                'Comentario del profesor: ${s.profesorComentario}',
                                style: t.bodySmall
                                    ?.copyWith(fontStyle: FontStyle.italic)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
