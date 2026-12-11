import 'package:flutter/material.dart';
import '../../screens/clase_panel_screen.dart';
import '../../screens/iniciar_clase_lector_screen.dart';
import '../../screens/justificantes_profesor_screen.dart'
    show contarDetallesPendientes;
import '../../screens/pedir_salon_screen.dart';
import '../../screens/qralumnos.dart';
import '../../screens/temas_clase_screen.dart';
import '../../service/api_result.dart';
import '../../service/api_service.dart';
import '../../service/session_service.dart';
import '../../theme/app_semantic_colors.dart';
import '../../theme/app_spacing.dart';
import '../../ui/date_format.dart';
import '../../ui/ui.dart';

/// Datos de "Hoy" del Profesor.
class ProfesorHoyData {
  ProfesorHoyData({
    required this.clases,
    required this.reservas,
    required this.pendientesDictamen,
  });

  final List<Map<String, dynamic>> clases;
  final List<Map<String, dynamic>> reservas;
  final int pendientesDictamen;

  /// Estado de la sesión de una clase según sus reservaciones activas
  /// (null si no se puede saber).
  String? estadoSesion(String claseId) {
    for (final r in reservas) {
      if ('${r['clase_id']}' == claseId) {
        final e = '${r['estado'] ?? ''}'.toLowerCase();
        if (e == 'en_curso' || e == 'programada') return e;
      }
    }
    return null;
  }

  /// Id de la reservación activa (en curso o programada) de la clase, si existe.
  String? reservacionActivaId(String claseId) {
    for (final r in reservas) {
      if ('${r['clase_id']}' == claseId) {
        final e = '${r['estado'] ?? ''}'.toLowerCase();
        final id = '${r['id'] ?? ''}';
        if ((e == 'en_curso' || e == 'programada') && id.isNotEmpty) return id;
      }
    }
    return null;
  }
}

/// Pestaña "Hoy" del Profesor (DEV-12).
class ProfesorHoyTab extends StatefulWidget {
  const ProfesorHoyTab({
    super.key,
    required this.userId,
    required this.nombre,
    this.onChanged,
  });

  final String userId;
  final String nombre;
  final VoidCallback? onChanged;

  @override
  State<ProfesorHoyTab> createState() => _ProfesorHoyTabState();
}

class _ProfesorHoyTabState extends State<ProfesorHoyTab> {
  final ApiService _api = ApiService();
  ApiResult<ProfesorHoyData>? _result; // null = cargando

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    if (mounted) setState(() => _result = null);
    try {
      final clases = await _api.getClasesHoyProfesor(widget.userId);
      final reservas =
          await _api.getReservacionesActivasProfesor(widget.userId);
      final justificantes =
          await _api.getJustificantesAprobadosByProfesor(widget.userId);
      if (!mounted) return;
      setState(() => _result = ApiResult.success(ProfesorHoyData(
            clases: clases,
            reservas: reservas,
            pendientesDictamen: contarDetallesPendientes(justificantes),
          )));
    } catch (e) {
      debugPrint('Error al cargar Hoy del profesor: $e');
      if (!mounted) return;
      setState(() => _result = ApiResult.failure(
            message: 'No se pudo cargar tu día.',
            networkError: true,
          ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView<ProfesorHoyData>(
      result: _result,
      onRetry: _cargar,
      isEmpty: (_) => false,
      builder: (context, d) => RefreshIndicator(
        semanticsLabel: 'Actualizar',
        onRefresh: _cargar,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ContentFrame(child: _layout(context, d)),
        ),
      ),
    );
  }

  Widget _layout(BuildContext context, ProfesorHoyData d) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final izquierda = <Widget>[
      _qrCard(context),
      const SizedBox(height: AppSpacing.md),
      _kpis(context, d),
    ];
    final derecha = <Widget>[_clases(context, d)];
    return LayoutBuilder(builder: (context, c) {
      final dos = c.maxWidth >= 640;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text('¡Hola, ${widget.nombre}!',
                style: t.headlineSmall?.copyWith(
                    color: scheme.primary, fontWeight: FontWeight.w700)),
          ),
          Text(fechaConDia(DateTime.now()),
              style: t.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
          const SizedBox(height: AppSpacing.md),
          if (dos)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Column(children: izquierda)),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: Column(children: derecha)),
              ],
            )
          else ...[
            ...izquierda,
            const SizedBox(height: AppSpacing.md),
            ...derecha,
          ],
        ],
      );
    });
  }

  Widget _qrCard(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: scheme.secondary, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.qr_code_2, size: 40, color: scheme.primary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('QR para iniciar o cerrar clase',
                          style:
                              t.titleMedium?.copyWith(color: scheme.primary)),
                      Text(
                        'Escanéalo en el lector del salón para iniciar o cerrar tu clase.',
                        style: t.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            PrimaryButton(
              label: 'Mostrar mi QR',
              icon: Icons.qr_code,
              expand: true,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => QRScreen(userId: widget.userId),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kpis(BuildContext context, ProfesorHoyData d) {
    final scope = RoleShellScope.of(context);
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    return KpiGrid(children: [
      KpiCard(
        label: 'Justificantes por dictaminar',
        value: '${d.pendientesDictamen}',
        icon: Icons.description,
        color: d.pendientesDictamen > 0 ? sem.pendiente : sem.presenteText,
        onTap: () => scope.select(2),
      ),
      KpiCard(
        label: 'Reservas activas de salón',
        value: '${d.reservas.length}',
        icon: Icons.meeting_room_outlined,
        color: sem.justificado,
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PedirSalonScreen(
                profesorId: widget.userId,
                nombreProfesor: widget.nombre,
                numeroEmpleado: SessionService().numeroEmpleado,
              ),
            ),
          );
          _cargar();
        },
      ),
    ]);
  }

  Widget _clases(BuildContext context, ProfesorHoyData d) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Clases de hoy'),
        if (d.clases.isEmpty)
          const Card(
            child: AppListTile(
              leading: Icon(Icons.event_available_outlined),
              title: 'No tienes clases programadas hoy',
            ),
          )
        else
          for (final c in d.clases) _claseCard(context, d, c),
      ],
    );
  }

  Widget _claseCard(
    BuildContext context,
    ProfesorHoyData d,
    Map<String, dynamic> c,
  ) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    final claseId = '${c['clase_id'] ?? c['id'] ?? ''}';
    final materia = '${c['materia_nombre'] ?? 'Clase'}';
    final grupo = '${c['grupo_codigo'] ?? ''}';
    final estado = d.estadoSesion(claseId);
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(materia,
                style: t.titleMedium?.copyWith(color: scheme.primary)),
            Text(
              '$grupo · ${c['hora_inicio'] ?? ''}-${c['hora_fin'] ?? ''}',
              style: t.bodyMedium,
            ),
            if (estado != null) ...[
              const SizedBox(height: AppSpacing.xs),
              StatusChip.custom(
                label: estado == 'en_curso'
                    ? 'Sesión en curso'
                    : 'Sesión programada',
                icon: estado == 'en_curso' ? Icons.play_circle : Icons.schedule,
                accent:
                    estado == 'en_curso' ? sem.presenteText : sem.justificado,
                textColor: sem.onStatusText,
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            PrimaryButton(
              label: 'Iniciar en el lector',
              icon: Icons.sensors,
              expand: true,
              onPressed: claseId.isEmpty
                  ? null
                  : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => IniciarClaseLectorScreen(
                            claseId: claseId,
                            nombreMateria: materia,
                            grupo: grupo,
                            reservacionId: d.reservacionActivaId(claseId),
                          ),
                        ),
                      ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              children: [
                TextButton.icon(
                  onPressed: claseId.isEmpty
                      ? null
                      : () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ClaseQrScreen(
                                claseId: claseId,
                                nombreMateria: materia,
                                grupo: grupo,
                              ),
                            ),
                          ),
                  icon: const Icon(Icons.qr_code_2),
                  label: const Text('Pase QR de clase'),
                ),
                TextButton.icon(
                  onPressed: claseId.isEmpty
                      ? null
                      : () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ClasePanelScreen(
                                claseId: claseId,
                                materiaNombre: materia,
                                grupo: grupo,
                              ),
                            ),
                          ),
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('Pasar lista'),
                ),
                TextButton.icon(
                  onPressed: claseId.isEmpty
                      ? null
                      : () => mostrarDialogoTema(
                            context,
                            claseId: claseId,
                            fecha: DateTime.now(),
                          ),
                  icon: const Icon(Icons.menu_book_outlined),
                  label: const Text('Tema del día'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
