import 'package:flutter/material.dart';
import '../../screens/anuncio_detalle_screen.dart';
import '../../screens/qralumnos.dart';
import '../../service/api_result.dart';
import '../../service/api_service.dart';
import '../../theme/app_semantic_colors.dart';
import '../../theme/app_spacing.dart';
import '../../ui/date_format.dart';
import '../../ui/ui.dart';

/// Datos del Inicio del Alumno.
class AlumnoInicioData {
  AlumnoInicioData({
    required this.grupo,
    required this.materias,
    required this.avisosNoLeidos,
    required this.justificantesEnCurso,
    required this.proximaClase,
  });

  final String? grupo;
  final List<Map<String, dynamic>> materias;
  final List<Map<String, dynamic>> avisosNoLeidos;
  final List<Map<String, dynamic>> justificantesEnCurso;
  final ProximaClase? proximaClase;

  /// Promedio simple de los porcentajes por materia (null si no hay).
  double? get asistenciaGlobal {
    final pcts = [
      for (final m in materias)
        if (m['porcentaje'] is num) (m['porcentaje'] as num).toDouble(),
    ];
    if (pcts.isEmpty) return null;
    return pcts.reduce((a, b) => a + b) / pcts.length;
  }

  int get materiasEnRiesgo => materias
      .where((m) => m['porcentaje'] is num && (m['porcentaje'] as num) < 80)
      .length;
}

class ProximaClase {
  ProximaClase(this.materia, this.inicio, this.horaFin, this.salon);

  final String materia;
  final DateTime inicio;
  final String horaFin;
  final String? salon;
}

/// Calcula la próxima clase a partir del horario semanal del grupo
/// (`dia_semana` 1=lunes..7=domingo, `hora_inicio` "HH:mm").
ProximaClase? calcularProximaClase(
  List<Map<String, dynamic>> horarios,
  DateTime ahora,
) {
  ProximaClase? mejor;
  for (final h in horarios) {
    final dia = (h['dia_semana'] as num?)?.toInt();
    final partes = '${h['hora_inicio'] ?? ''}'.split(':');
    if (dia == null || partes.length < 2) continue;
    final hh = int.tryParse(partes[0]);
    final mm = int.tryParse(partes[1]);
    if (hh == null || mm == null) continue;
    var delta = dia - ahora.weekday;
    var inicio = DateTime(ahora.year, ahora.month, ahora.day + delta, hh, mm);
    if (!inicio.isAfter(ahora)) {
      delta += 7;
      inicio = DateTime(ahora.year, ahora.month, ahora.day + delta, hh, mm);
    }
    if (mejor == null || inicio.isBefore(mejor.inicio)) {
      final salon =
          (h['salon_hoy_nombre'] ?? h['salon_nombre'] ?? h['salon_numero'])
              ?.toString();
      mejor = ProximaClase(
        '${h['materia_nombre'] ?? 'Clase'}',
        inicio,
        '${h['hora_fin'] ?? ''}',
        salon,
      );
    }
  }
  return mejor;
}

/// Inicio del Alumno (DEV-07).
class AlumnoInicioTab extends StatefulWidget {
  const AlumnoInicioTab({
    super.key,
    required this.userId,
    required this.primerNombre,
    this.onChanged,
  });

  final String userId;
  final String primerNombre;

  /// Se invoca tras cargar/abrir avisos para refrescar contadores del shell.
  final VoidCallback? onChanged;

  @override
  State<AlumnoInicioTab> createState() => _AlumnoInicioTabState();
}

class _AlumnoInicioTabState extends State<AlumnoInicioTab> {
  final ApiService _api = ApiService();
  ApiResult<AlumnoInicioData>? _result; // null = cargando

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    if (mounted) setState(() => _result = null);
    try {
      final datos = await _api.getDatosEstudiante(widget.userId);
      final anuncios = await _api.getAnunciosByAlumno(widget.userId);
      final justificantes = await _api.getJustificantesByAlumno(widget.userId);
      final grupoId = (datos?['usuario'] as Map?)?['grupo_id']?.toString();
      ProximaClase? proxima;
      if (grupoId != null && grupoId.isNotEmpty) {
        try {
          proxima = calcularProximaClase(
            await _api.getHorarioSemanal(grupoId: grupoId),
            DateTime.now(),
          );
        } catch (e) {
          debugPrint('Próxima clase no disponible: $e');
        }
      }
      if (!mounted) return;
      setState(() {
        _result = ApiResult.success(AlumnoInicioData(
          grupo: datos?['grupo'] as String?,
          materias: ((datos?['materias'] as List<dynamic>?) ?? const [])
              .cast<Map<String, dynamic>>(),
          avisosNoLeidos:
              anuncios.where((a) => a['leido'] != true).take(3).toList(),
          justificantesEnCurso: justificantes
              .where((j) =>
                  (j['estado'] ?? 'pendiente').toString().toLowerCase() ==
                  'pendiente')
              .toList(),
          proximaClase: proxima,
        ));
      });
    } catch (e) {
      debugPrint('Error al cargar el inicio del alumno: $e');
      if (!mounted) return;
      setState(() => _result = ApiResult.failure(
            message: 'No se pudo cargar tu inicio.',
            networkError: true,
          ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AsyncView<AlumnoInicioData>(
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

  Widget _layout(BuildContext context, AlumnoInicioData d) {
    final saludo = _saludo(context, d);
    final izquierda = <Widget>[
      _qrCard(context),
      const SizedBox(height: AppSpacing.md),
      _kpis(context, d),
      if (d.proximaClase != null) ...[
        const SizedBox(height: AppSpacing.md),
        _proximaClase(context, d.proximaClase!),
      ],
    ];
    final derecha = <Widget>[
      _avisos(context, d),
      const SizedBox(height: AppSpacing.md),
      _justificantes(context, d),
    ];
    return LayoutBuilder(builder: (context, c) {
      final dos = c.maxWidth >= 640;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          saludo,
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
            ...derecha
          ],
        ],
      );
    });
  }

  Widget _saludo(BuildContext context, AlumnoInicioData d) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      header: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('¡Hola, ${widget.primerNombre}!',
              style: t.headlineSmall?.copyWith(
                  color: scheme.primary, fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            [
              if (d.grupo != null && d.grupo!.isNotEmpty) 'Grupo ${d.grupo}',
              fechaConDia(DateTime.now()),
            ].join(' · '),
            style: t.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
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
                      Text('QR para pase de lista',
                          style:
                              t.titleMedium?.copyWith(color: scheme.primary)),
                      Text(
                        'Escanéalo en el lector del salón al entrar y al salir de tu clase.',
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

  Widget _kpis(BuildContext context, AlumnoInicioData d) {
    final scope = RoleShellScope.of(context);
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    final global = d.asistenciaGlobal;
    return KpiGrid(children: [
      KpiCard(
        label: 'Asistencia global',
        value: global == null ? '—' : '${global.round()}%',
        icon: Icons.fact_check,
        color: sem.presenteText,
        onTap: () => scope.select(1),
      ),
      KpiCard(
        label: 'Materias en riesgo (<80 %)',
        value: '${d.materiasEnRiesgo}',
        icon: d.materiasEnRiesgo > 0 ? Icons.error : Icons.check_circle,
        color: d.materiasEnRiesgo > 0 ? sem.faltaAccent : sem.presenteText,
        onTap: () => scope.select(1),
      ),
    ]);
  }

  Widget _proximaClase(BuildContext context, ProximaClase p) {
    final dia = DateTime(p.inicio.year, p.inicio.month, p.inicio.day);
    final hoy = DateTime.now();
    final delta = dia.difference(DateTime(hoy.year, hoy.month, hoy.day)).inDays;
    final cuando =
        delta == 0 ? 'Hoy' : (delta == 1 ? 'Mañana' : fechaConDia(p.inicio));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Próxima clase'),
        Card(
          child: AppListTile(
            leading: Icon(Icons.schedule,
                color: Theme.of(context).colorScheme.secondary),
            title: p.materia,
            subtitle:
                '$cuando · ${horaCorta(p.inicio)}-${p.horaFin}${p.salon != null ? ' · ${p.salon}' : ''}',
          ),
        ),
      ],
    );
  }

  Widget _avisos(BuildContext context, AlumnoInicioData d) {
    final scope = RoleShellScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Avisos sin leer',
          actionLabel: 'Ver todos',
          onAction: () => scope.select(3),
        ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: d.avisosNoLeidos.isEmpty
              ? const AppListTile(
                  leading: Icon(Icons.mark_email_read_outlined),
                  title: 'No tienes avisos nuevos',
                )
              : Column(
                  children: [
                    for (var i = 0; i < d.avisosNoLeidos.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      AppListTile(
                        leading: const Icon(Icons.campaign_outlined),
                        title: '${d.avisosNoLeidos[i]['titulo'] ?? 'Aviso'}',
                        subtitle:
                            '${d.avisosNoLeidos[i]['materia_nombre'] ?? ''}',
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AnuncioDetalleScreen(
                                anuncio: d.avisosNoLeidos[i],
                                userId: widget.userId,
                              ),
                            ),
                          );
                          widget.onChanged?.call();
                          _cargar();
                        },
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _justificantes(BuildContext context, AlumnoInicioData d) {
    final scope = RoleShellScope.of(context);
    final n = d.justificantesEnCurso.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Justificantes en curso',
          actionLabel: 'Ver todos',
          onAction: () => scope.select(2),
        ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: n == 0
              ? const AppListTile(
                  leading: Icon(Icons.description_outlined),
                  title: 'No tienes justificantes en revisión',
                )
              : Column(
                  children: [
                    for (var i = 0; i < n && i < 3; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      AppListTile(
                        leading: StatusChip.justificanteOf(
                            context, JustificanteEstado.pendiente),
                        title:
                            '${d.justificantesEnCurso[i]['titulo'] ?? 'Justificante'}',
                        onTap: () => scope.select(2),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}
