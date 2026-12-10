import 'package:flutter/material.dart';
import '../service/api_result.dart';
import '../service/api_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/ui.dart';
import 'clase_panel_screen.dart';

/// Grupos asignados al profesor en una materia. Cada grupo abre el panel de la
/// clase (Asistencia · Temas · Calificaciones · Alumnos · Justificantes).
class GruposScreen extends StatefulWidget {
  final String materiaId;
  final String materiaNombre;

  const GruposScreen({
    super.key,
    required this.materiaId,
    required this.materiaNombre,
  });

  @override
  State<GruposScreen> createState() => _GruposScreenState();
}

class _GruposScreenState extends State<GruposScreen> {
  final ApiService _apiService = ApiService();
  ApiResult<List<Map<String, dynamic>>>? _result; // null = cargando

  @override
  void initState() {
    super.initState();
    _cargarGrupos();
  }

  Future<void> _cargarGrupos() async {
    if (mounted) setState(() => _result = null);
    try {
      final list = await _apiService.getGruposByMateria(widget.materiaId);
      if (!mounted) return;
      setState(() => _result = ApiResult.success(
            list,
            fromCache: _apiService.lastDataFromCache,
          ));
    } catch (e) {
      debugPrint('Error al cargar grupos: $e');
      if (!mounted) return;
      setState(() => _result = ApiResult.failure(
            message: 'No se pudieron cargar los grupos.',
            networkError: true,
          ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    return SessionWrapper(
      child: Scaffold(
        appBar: AppTopBar(
          title: 'Grupos asignados',
          subtitle: widget.materiaNombre,
          actions: [
            AppAction(
              icon: Icons.refresh,
              label: 'Actualizar',
              onPressed: _cargarGrupos,
            ),
          ],
        ),
        body: AsyncView<List<Map<String, dynamic>>>(
          result: _result,
          onRetry: _cargarGrupos,
          emptyIcon: Icons.groups_outlined,
          emptyTitle: 'No hay grupos asignados',
          builder: (context, grupos) => RefreshIndicator(
            semanticsLabel: 'Actualizar',
            onRefresh: _cargarGrupos,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                ContentFrame(
                  child: Column(
                    children: [
                      for (final item in grupos) _tarjeta(context, item, sem),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tarjeta(
    BuildContext context,
    Map<String, dynamic> item,
    AppSemanticColors sem,
  ) {
    final claseId = (item['clase_id'] ?? item['id'] ?? '').toString();
    final grupo = (item['grupo'] ?? item['nombre'] ?? 'Sin grupo').toString();
    final totalAlumnos = item['total_alumnos']?.toString();
    final periodo = item['periodo']?.toString();
    final horario = (item['horario'] ?? '').toString();
    final salonHoy = (item['salon_hoy'] ?? '').toString();
    final detalle = [
      if (totalAlumnos != null) '$totalAlumnos alumnos',
      if (periodo != null && periodo.isNotEmpty) periodo,
      if (horario.isNotEmpty) horario,
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppListTile(
            leading: const Icon(Icons.groups),
            title: 'Grupo $grupo',
            subtitle: detalle.isEmpty ? null : detalle,
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ClasePanelScreen(
                  claseId: claseId,
                  materiaNombre: widget.materiaNombre,
                  grupo: grupo,
                  materiaId: widget.materiaId,
                ),
              ),
            ),
          ),
          if (salonHoy.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm),
              child: Row(
                children: [
                  Icon(Icons.meeting_room_outlined, color: sem.retardoAccent),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text('Cambio de aula hoy: $salonHoy',
                        style: Theme.of(context).textTheme.labelLarge),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
