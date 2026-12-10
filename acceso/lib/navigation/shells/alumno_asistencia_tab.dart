import 'package:flutter/material.dart';
import '../../screens/asistencia_materia.dart';
import '../../service/api_result.dart';
import '../../service/api_service.dart';
import '../../service/session_service.dart';
import '../../theme/app_spacing.dart';
import '../../ui/ui.dart';

/// Pestaña Asistencia del Alumno (DEV-08): lista de materias con barra de
/// porcentaje; en pantallas anchas muestra el detalle al lado (lista + detalle).
class AlumnoAsistenciaTab extends StatefulWidget {
  const AlumnoAsistenciaTab({super.key, required this.userId});

  final String userId;

  @override
  State<AlumnoAsistenciaTab> createState() => _AlumnoAsistenciaTabState();
}

class _AlumnoAsistenciaTabState extends State<AlumnoAsistenciaTab> {
  final ApiService _api = ApiService();
  ApiResult<List<Map<String, dynamic>>>? _result; // null = cargando
  String? _grupo;
  String? _seleccionada; // claseId (panel de detalle en pantallas anchas)

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    await SessionService().recordActivity();
    if (mounted) setState(() => _result = null);
    try {
      final datos = await _api.getDatosEstudiante(widget.userId);
      if (!mounted) return;
      final materias = ((datos?['materias'] as List<dynamic>?) ?? const [])
          .cast<Map<String, dynamic>>();
      setState(() {
        _grupo = datos?['grupo'] as String?;
        _result = ApiResult.success(materias);
        _seleccionada ??=
            materias.isEmpty ? null : materias.first['id']?.toString();
      });
    } catch (e) {
      debugPrint('Error al cargar datos del estudiante: $e');
      if (!mounted) return;
      setState(() => _result = ApiResult.failure(
            message: 'No se pudo cargar tu asistencia.',
            networkError: true,
          ));
    }
  }

  AsistenciaMateriaScreen _detalle(Map<String, dynamic> m,
      {required bool embedded}) {
    return AsistenciaMateriaScreen(
      key: ValueKey('detalle-${m['id']}-$embedded'),
      userId: widget.userId,
      claseId: '${m['id'] ?? ''}',
      materiaNombre: '${m['nombre'] ?? 'Sin nombre'}',
      porcentaje: (m['porcentaje'] as num?)?.toInt() ?? 0,
      grupo: _grupo ?? 'Sin grupo',
      docente: m['docente'] as String?,
      embedded: embedded,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<Map<String, dynamic>>>(
      result: _result,
      onRetry: _cargar,
      emptyIcon: Icons.school_outlined,
      emptyTitle: 'No hay materias registradas',
      emptyMessage: 'Contacta con tu tutor',
      builder: (context, materias) => LayoutBuilder(builder: (context, c) {
        final dividido = c.maxWidth >= 720;
        final lista = RefreshIndicator(
          semanticsLabel: 'Actualizar',
          onRefresh: _cargar,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              SectionHeader(
                title: 'Registro de asistencias',
                subtitle: _grupo != null ? 'Grupo $_grupo' : null,
              ),
              for (final m in materias)
                _MateriaCard(
                  materia: m,
                  seleccionada:
                      dividido && m['id']?.toString() == _seleccionada,
                  onTap: () {
                    SessionService().recordActivity();
                    if (dividido) {
                      setState(() => _seleccionada = m['id']?.toString());
                    } else {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => _detalle(m, embedded: false),
                        ),
                      );
                    }
                  },
                ),
            ],
          ),
        );
        if (!dividido) return lista;
        final sel = materias.firstWhere(
          (m) => m['id']?.toString() == _seleccionada,
          orElse: () => materias.first,
        );
        return Row(
          children: [
            SizedBox(width: 340, child: lista),
            const VerticalDivider(width: 1),
            Expanded(child: _detalle(sel, embedded: true)),
          ],
        );
      }),
    );
  }
}

class _MateriaCard extends StatelessWidget {
  const _MateriaCard({
    required this.materia,
    required this.onTap,
    required this.seleccionada,
  });

  final Map<String, dynamic> materia;
  final VoidCallback onTap;
  final bool seleccionada;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final pct = (materia['porcentaje'] as num?)?.toInt() ?? 0;
    final nivel = NivelAsistencia.fromPorcentaje(pct);
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: seleccionada
            ? BorderSide(color: scheme.secondary, width: 2)
            : BorderSide.none,
      ),
      child: Semantics(
        button: true,
        label: '${materia['nombre']}, asistencia $pct por ciento. Ver detalle',
        excludeSemantics: true,
        onTap: onTap,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          '${materia['nombre'] ?? 'Sin nombre'}',
                          style: t.titleMedium?.copyWith(color: scheme.primary),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text('$pct%',
                          style: t.titleLarge?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: LinearProgressIndicator(
                      value: pct.clamp(0, 100) / 100,
                      minHeight: 8,
                      backgroundColor: scheme.surfaceContainerHigh,
                      color: scheme.secondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xxs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      StatusChip.nivelOf(context, nivel),
                      if (materia['docente'] != null)
                        Text('${materia['docente']}',
                            style: t.bodySmall
                                ?.copyWith(color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
