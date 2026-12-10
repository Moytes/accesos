import 'package:flutter/material.dart';
import '../service/api_result.dart';
import '../service/api_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/date_format.dart';
import '../ui/ui.dart';

class _Ficha {
  _Ficha(this.stats, this.inasistencias, this.kardex);

  final Map<String, int> stats;
  final List<Map<String, dynamic>> inasistencias;
  final List<Map<String, dynamic>> kardex;
}

/// Ficha del alumno en SOLO LECTURA (Tutor): estadísticas e inasistencias de la
/// clase y kárdex. El backend lo permite al tutor del grupo del alumno
/// (`OwnershipGuard.EnsureCanReadAlumnoAsync`). Sin ningún control de edición.
class FichaAlumnoLecturaScreen extends StatefulWidget {
  const FichaAlumnoLecturaScreen({
    super.key,
    required this.alumnoId,
    required this.alumnoNombre,
    required this.claseId,
    this.materiaNombre,
    this.matricula,
  });

  final String alumnoId;
  final String alumnoNombre;
  final String claseId;
  final String? materiaNombre;
  final String? matricula;

  @override
  State<FichaAlumnoLecturaScreen> createState() =>
      _FichaAlumnoLecturaScreenState();
}

class _FichaAlumnoLecturaScreenState extends State<FichaAlumnoLecturaScreen> {
  final ApiService _api = ApiService();
  ApiResult<_Ficha>? _result; // null = cargando

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    if (mounted) setState(() => _result = null);
    try {
      final stats =
          await _api.getEstadisticasAsistencia(widget.alumnoId, widget.claseId);
      final inas = await _api.getInasistenciasByAlumnoYMateria(
          widget.alumnoId, widget.claseId);
      final kardex = await _api.getKardexAlumno(widget.alumnoId);
      if (!mounted) return;
      setState(() => _result = ApiResult.success(_Ficha(stats, inas, kardex)));
    } catch (e) {
      debugPrint('Error al cargar la ficha del alumno: $e');
      if (!mounted) return;
      setState(() => _result = ApiResult.failure(
            message: 'No se pudo cargar la ficha del alumno.',
            networkError: true,
          ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SessionWrapper(
      child: Scaffold(
        appBar: AppTopBar(
          title: 'Ficha del alumno',
          subtitle: widget.alumnoNombre,
          actions: [
            AppAction(
                icon: Icons.refresh, label: 'Actualizar', onPressed: _cargar),
          ],
        ),
        body: AsyncView<_Ficha>(
          result: _result,
          onRetry: _cargar,
          isEmpty: (_) => false,
          builder: (context, f) => RefreshIndicator(
            semanticsLabel: 'Actualizar',
            onRefresh: _cargar,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: ContentFrame(child: _contenido(context, f)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _contenido(BuildContext context, _Ficha f) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;

    // Kárdex agrupado por materia.
    final porMateria = <String, List<Map<String, dynamic>>>{};
    for (final row in f.kardex) {
      final mat = (row['materia_nombre'] ??
              row['materiaNombre'] ??
              row['materia'] ??
              'Materia')
          .toString();
      porMateria.putIfAbsent(mat, () => []).add(row);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.alumnoNombre,
                    style: t.titleLarge?.copyWith(color: scheme.primary)),
                if ((widget.matricula ?? '').isNotEmpty)
                  Text('Matrícula: ${widget.matricula}', style: t.bodyMedium),
                if (widget.materiaNombre != null)
                  Text('Materia: ${widget.materiaNombre}', style: t.bodyMedium),
                const SizedBox(height: AppSpacing.xs),
                StatusChip.custom(
                  label: 'Solo consulta',
                  icon: Icons.visibility_outlined,
                  accent: sem.justificado,
                  textColor: sem.onStatusText,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        KpiGrid(children: [
          KpiCard(
              label: 'Presentes',
              value: '${f.stats['presentes']}',
              icon: Icons.check_circle,
              color: sem.presenteText),
          KpiCard(
              label: 'Retardos',
              value: '${f.stats['retardos']}',
              icon: Icons.schedule,
              color: sem.retardoAccent),
          KpiCard(
              label: 'Faltas',
              value: '${f.stats['faltas']}',
              icon: Icons.cancel,
              color: sem.faltaAccent),
          KpiCard(
              label: 'Justificados',
              value: '${f.stats['justificados']}',
              icon: Icons.assignment_turned_in,
              color: sem.justificado),
        ]),
        const SizedBox(height: AppSpacing.md),
        const SectionHeader(title: 'Inasistencias de esta materia'),
        Card(
          clipBehavior: Clip.antiAlias,
          child: f.inasistencias.isEmpty
              ? const AppListTile(
                  leading: Icon(Icons.check_circle_outline),
                  title: 'Sin inasistencias registradas',
                )
              : Column(
                  children: [
                    for (var i = 0; i < f.inasistencias.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      Builder(builder: (context) {
                        final d = parseFechaLocal(f.inasistencias[i]['fecha']);
                        return AppListTile(
                          leading:
                              Icon(Icons.event_busy, color: sem.faltaAccent),
                          title: d == null
                              ? '${f.inasistencias[i]['fecha']}'
                              : fechaLarga(d),
                          subtitle:
                              d == null ? null : 'Falta · ${horaCorta(d)}',
                        );
                      }),
                    ],
                  ],
                ),
        ),
        const SizedBox(height: AppSpacing.md),
        const SectionHeader(title: 'Kárdex'),
        if (porMateria.isEmpty)
          const Card(
            child: AppListTile(
              leading: Icon(Icons.school_outlined),
              title: 'Sin calificaciones registradas',
            ),
          )
        else
          for (final e in porMateria.entries)
            Card(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.key,
                        style: t.titleMedium?.copyWith(color: scheme.primary)),
                    const SizedBox(height: AppSpacing.xs),
                    for (final r in e.value)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                        child: Text(
                          'Parcial ${r['parcial'] ?? '-'}: ${r['calificacion'] ?? '--'}${r['nivel'] != null ? ' (${r['nivel']})' : ''}',
                          style: t.bodyMedium,
                        ),
                      ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}
