import 'package:flutter/material.dart';
import '../service/api_result.dart';
import '../service/api_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/date_format.dart';
import '../ui/ui.dart';
import 'justificantes_alumno_screen.dart';

/// Datos cargados del detalle de una materia.
class _DetalleAsistencia {
  _DetalleAsistencia(this.stats, this.inasistencias);

  final Map<String, int> stats;
  final List<Map<String, dynamic>> inasistencias;
}

/// Detalle de asistencia de una materia (Alumno): porcentaje, KPIs P/R/F/J,
/// inasistencias con acción "Justificar" y regla de asistencia.
/// [embedded]: sin AppBar ni SessionWrapper (panel de detalle en pantallas
/// anchas).
class AsistenciaMateriaScreen extends StatefulWidget {
  final String materiaNombre;
  final int porcentaje;
  final String grupo;
  final String? docente;
  final String userId;
  final String claseId;
  final bool embedded;

  const AsistenciaMateriaScreen({
    Key? key,
    required this.materiaNombre,
    required this.porcentaje,
    required this.grupo,
    this.docente,
    required this.userId,
    required this.claseId,
    this.embedded = false,
  }) : super(key: key);

  @override
  State<AsistenciaMateriaScreen> createState() =>
      _AsistenciaMateriaScreenState();
}

class _AsistenciaMateriaScreenState extends State<AsistenciaMateriaScreen> {
  final ApiService _apiService = ApiService();
  ApiResult<_DetalleAsistencia>? _result; // null = cargando

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  @override
  void didUpdateWidget(covariant AsistenciaMateriaScreen old) {
    super.didUpdateWidget(old);
    if (old.claseId != widget.claseId) _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    if (mounted) setState(() => _result = null);
    try {
      final stats = await _apiService.getEstadisticasAsistencia(
        widget.userId,
        widget.claseId,
      );
      final inasistencias = await _apiService.getInasistenciasByAlumnoYMateria(
        widget.userId,
        widget.claseId,
      );
      if (!mounted) return;
      setState(() => _result = ApiResult.success(
            _DetalleAsistencia(stats, inasistencias),
          ));
    } catch (e) {
      debugPrint('Error al cargar detalle de asistencia: $e');
      if (!mounted) return;
      setState(() => _result = ApiResult.failure(
            message: 'No se pudo cargar el detalle de asistencia.',
            networkError: true,
          ));
    }
  }

  Future<void> _justificar(Map<String, dynamic> inasistencia) async {
    final fecha = parseFechaLocal(inasistencia['fecha']);
    final creado = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CrearJustificanteScreen(
          userId: widget.userId,
          initialFecha: fecha == null ? null : fechaIso(fecha),
        ),
      ),
    );
    if (creado == true) _cargarDatos();
  }

  @override
  Widget build(BuildContext context) {
    final body = AsyncView<_DetalleAsistencia>(
      result: _result,
      onRetry: _cargarDatos,
      isEmpty: (_) => false,
      builder: (context, d) => RefreshIndicator(
        semanticsLabel: 'Actualizar',
        onRefresh: _cargarDatos,
        child: _contenido(context, d),
      ),
    );
    if (widget.embedded) return Material(child: body);
    return SessionWrapper(
      child: Scaffold(
        appBar: AppTopBar(
          title: 'Detalle de asistencia',
          subtitle: widget.materiaNombre,
        ),
        body: body,
      ),
    );
  }

  Widget _contenido(BuildContext context, _DetalleAsistencia d) {
    final ancho = MediaQuery.sizeOf(context).width;
    final dosColumnas =
        ancho >= 840 && !widget.embedded || (widget.embedded && ancho >= 1100);
    final resumen = [
      _resumen(context, d),
      const SizedBox(height: AppSpacing.md),
      _kpis(context, d),
      const SizedBox(height: AppSpacing.md),
      _reglaAsistencia(context),
    ];
    final historial = _historial(context, d);

    final child = dosColumnas
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Column(children: resumen)),
              const SizedBox(width: AppSpacing.lg),
              Expanded(child: historial),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...resumen,
              const SizedBox(height: AppSpacing.md),
              historial
            ],
          );

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: ContentFrame(child: child),
    );
  }

  Widget _resumen(BuildContext context, _DetalleAsistencia d) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final nivel = NivelAsistencia.fromPorcentaje(widget.porcentaje);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.materiaNombre, style: t.titleLarge),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'Grupo ${widget.grupo} · Docente: ${widget.docente ?? 'Sin asignar'}',
              style: t.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${widget.porcentaje}%',
                  style: t.displaySmall?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Flexible(child: StatusChip.nivelOf(context, nivel)),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Semantics(
              label: 'Porcentaje de asistencia ${widget.porcentaje} por ciento',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: LinearProgressIndicator(
                  value: (widget.porcentaje.clamp(0, 100)) / 100,
                  minHeight: 10,
                  backgroundColor: scheme.surfaceContainerHigh,
                  color: scheme.secondary,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${d.stats['presentes']} asistencias de ${d.stats['total']} clases',
              style: t.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _kpis(BuildContext context, _DetalleAsistencia d) {
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    return KpiGrid(children: [
      KpiCard(
        label: 'Presentes',
        value: '${d.stats['presentes']}',
        icon: Icons.check_circle,
        color: sem.presenteText,
      ),
      KpiCard(
        label: 'Retardos',
        value: '${d.stats['retardos']}',
        icon: Icons.schedule,
        color: sem.retardoAccent,
      ),
      KpiCard(
        label: 'Faltas',
        value: '${d.stats['faltas']}',
        icon: Icons.cancel,
        color: sem.faltaAccent,
      ),
      KpiCard(
        label: 'Justificados',
        value: '${d.stats['justificados']}',
        icon: Icons.assignment_turned_in,
        color: sem.justificado,
      ),
    ]);
  }

  Widget _reglaAsistencia(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.surfaceContainer,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, color: scheme.secondary),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Cómo se registra tu asistencia', style: t.titleMedium),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    'Entrada a tiempo: hasta 5 minutos después de iniciar la clase. '
                    'Retardo: a partir del minuto 6. '
                    'Salida: escanea de nuevo en los últimos 5 minutos de la clase. '
                    'Sin salida registrada, la asistencia cuenta como falta.',
                    style: t.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _historial(BuildContext context, _DetalleAsistencia d) {
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Historial de inasistencias',
          subtitle: '${d.stats['faltas']} faltas registradas',
        ),
        if (d.inasistencias.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: _SinInasistencias(),
            ),
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < d.inasistencias.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _tileInasistencia(context, d.inasistencias[i], sem),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _tileInasistencia(
    BuildContext context,
    Map<String, dynamic> inasistencia,
    AppSemanticColors sem,
  ) {
    final fecha = parseFechaLocal(inasistencia['fecha']);
    return AppListTile(
      leading: Icon(Icons.event_busy, color: sem.faltaAccent),
      title: fecha == null ? '${inasistencia['fecha']}' : fechaLarga(fecha),
      subtitle: fecha == null ? null : 'Falta · ${horaCorta(fecha)}',
      semanticLabel: fecha == null ? null : 'Falta el ${fechaLarga(fecha)}',
      trailing: TextButton.icon(
        onPressed: () => _justificar(inasistencia),
        icon: const Icon(Icons.description_outlined),
        label: const Text('Justificar'),
      ),
    );
  }
}

/// Estado vacío positivo del historial.
class _SinInasistencias extends StatelessWidget {
  const _SinInasistencias();

  @override
  Widget build(BuildContext context) {
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    final t = Theme.of(context).textTheme;
    return Column(
      children: [
        Icon(Icons.check_circle_outline, size: 56, color: sem.presenteText),
        const SizedBox(height: AppSpacing.sm),
        Text('¡Excelente!',
            style: t.titleLarge?.copyWith(color: sem.presenteText)),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          'No tienes inasistencias registradas en esta materia',
          textAlign: TextAlign.center,
          style: t.bodyMedium,
        ),
      ],
    );
  }
}
