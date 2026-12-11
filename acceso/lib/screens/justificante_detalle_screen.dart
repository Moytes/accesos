import 'package:flutter/material.dart';

import '../models/justificante.dart';
import '../service/api_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/date_format.dart';
import '../ui/ui.dart';
import '../widgets/common_widgets.dart';
import '../widgets/dictamen_por_materia.dart';
import '../widgets/justificante_widgets.dart';
import 'justificantes_acciones.dart';

/// Quién consulta el detalle: define las acciones disponibles.
enum JustificanteModo { tutor, profesor }

/// Detalle de un justificante, reutilizable por Tutor y Profesor.
///
/// - Tutor: ve todas las sesiones; si `estado_tutor == 'pendiente'` tiene una
///   barra inferior con Rechazar/Aprobar. Al revisar cierra devolviendo el
///   [AccionResultado] (la lista recarga).
/// - Profesor: ve solo las sesiones recibidas (las de sus clases) y puede
///   dictaminarlas; avisa con [onCambio] para que la lista recargue.
class JustificanteDetalleScreen extends StatefulWidget {
  const JustificanteDetalleScreen({
    super.key,
    required this.justificante,
    required this.modo,
    this.tutorId = '',
    this.onCambio,
    this.pendienteDeEnvio = false,
    this.api,
  });

  final Justificante justificante;
  final JustificanteModo modo;
  final String tutorId;
  final VoidCallback? onCambio;

  /// La revisión del tutor ya quedó en la cola offline.
  final bool pendienteDeEnvio;

  /// Inyectable para pruebas.
  final ApiService? api;

  @override
  State<JustificanteDetalleScreen> createState() =>
      _JustificanteDetalleScreenState();
}

class _JustificanteDetalleScreenState extends State<JustificanteDetalleScreen> {
  late final ApiService _api = widget.api ?? ApiService();
  late Justificante _j = widget.justificante;
  bool _ocupado = false;
  Map<String, String> _docentes = const {};

  bool get _esTutor => widget.modo == JustificanteModo.tutor;

  @override
  void initState() {
    super.initState();
    if (_esTutor) _cargarDocentes();
  }

  /// Carga no bloqueante: si falla no se muestran los docentes.
  Future<void> _cargarDocentes() async {
    var grupo = _j.grupo;
    if (grupo.isEmpty && _j.sesiones.isNotEmpty) {
      grupo = _j.sesiones.first.grupo;
    }
    if (grupo.isEmpty) return;
    try {
      final lista = await _api.getMateriasByGrupoConProfesor(grupo);
      if (!mounted) return;
      setState(() => _docentes = docentesPorClaseDe(lista));
    } catch (e) {
      debugPrint('Docentes no disponibles: $e');
    }
  }

  Future<void> _revisar(bool aprobar) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    final r = await revisarComoTutor(
      context,
      api: _api,
      justificante: _j,
      tutorId: widget.tutorId,
      aprobar: aprobar,
    );
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (r == AccionResultado.exito || r == AccionResultado.encolado) {
      Navigator.pop(context, r);
    }
  }

  void _marcarSesiones(Iterable<JustificanteSesion> objetivo, String estado) {
    final ids = objetivo.map((s) => s.id).toSet();
    setState(() {
      _j = _j.conSesiones([
        for (final s in _j.sesiones)
          ids.contains(s.id) ? s.copyWith(estadoProfesor: estado) : s,
      ]);
    });
    widget.onCambio?.call();
  }

  Future<void> _dictaminar(JustificanteSesion s, bool aceptar) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    final r =
        await dictaminarSesion(context, api: _api, sesion: s, aceptar: aceptar);
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (r == AccionResultado.exito || r == AccionResultado.encolado) {
      _marcarSesiones([s], aceptar ? kSesionAplicada : kSesionRechazada);
    }
  }

  Future<void> _dictaminarTodas(bool aceptar) async {
    if (_ocupado) return;
    final pendientes = _j.sesiones.where((s) => s.pendiente).toList();
    setState(() => _ocupado = true);
    final r = await dictaminarTodas(context,
        api: _api, justificante: _j, pendientes: pendientes, aceptar: aceptar);
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (r == AccionResultado.exito || r == AccionResultado.encolado) {
      _marcarSesiones(pendientes, aceptar ? kSesionAplicada : kSesionRechazada);
    }
  }

  @override
  Widget build(BuildContext context) {
    final puedeRevisar =
        _esTutor && _j.tutorPendiente && !widget.pendienteDeEnvio;
    final scaffold = Scaffold(
      appBar: const AppTopBar(title: 'Detalle del justificante'),
      body: ListView(
        children: [
          ContentFrame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _encabezadoAlumno(context),
                const SizedBox(height: AppSpacing.sm),
                _motivo(context),
                if (_j.evidencias.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  const SectionHeader(title: 'Evidencias'),
                  EvidencePreviewStrip(rawUrlsCsv: _j.evidencias.join(',')),
                ],
                const SizedBox(height: AppSpacing.sm),
                _esTutor
                    ? DictamenPorMateria(
                        justificante: _j, docentesPorClase: _docentes)
                    : _sesiones(context),
                const SizedBox(height: AppSpacing.sm),
                const SectionHeader(title: 'Seguimiento'),
                _timeline(context),
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: puedeRevisar ? _barraTutor(context) : null,
    );
    return SessionWrapper(child: scaffold);
  }

  Widget _barraTutor(BuildContext context) {
    return Material(
      elevation: 8,
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: SecondaryButton(
                  label: 'Rechazar',
                  icon: Icons.close,
                  onPressed: _ocupado ? null : () => _revisar(false),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: PrimaryButton(
                  label: 'Aprobar',
                  icon: Icons.check,
                  loading: _ocupado,
                  onPressed: () => _revisar(true),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _encabezadoAlumno(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AlumnoAvatar(_j, radius: 26),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(_j.nombreMostrar,
                        style: t.titleMedium?.copyWith(color: scheme.primary)),
                  ),
                  if (_j.matricula.isNotEmpty)
                    Text('Matrícula: ${_j.matricula}', style: t.bodyMedium),
                  if (_j.grupo.isNotEmpty)
                    Text('Grupo: ${_j.grupo}', style: t.bodyMedium),
                  if ((_j.correo ?? '').isNotEmpty)
                    Text(_j.correo!, style: t.bodySmall),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      chipEstadoTutor(context, _j.estadoTutor),
                      if (widget.pendienteDeEnvio) _chipPendienteEnvio(context),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chipPendienteEnvio(BuildContext context) {
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    return StatusChip.custom(
      label: 'PENDIENTE DE ENVÍO',
      icon: Icons.cloud_upload_outlined,
      accent: sem.pendiente,
      textColor: sem.onStatusText,
    );
  }

  Widget _motivo(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final rango = rangoFechas(_j.fechasOrdenadas);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Motivo',
                style: t.labelLarge
                    ?.copyWith(color: Theme.of(context).colorScheme.primary)),
            const SizedBox(height: AppSpacing.xxs),
            Text(_j.tituloMostrar, style: t.titleMedium),
            if (_j.asunto.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(_j.asunto, style: t.bodyMedium),
            ],
            if (rango.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text('Faltas: $rango', style: t.bodyMedium),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sesiones(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final sesiones = _j.sesiones;
    if (sesiones.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(title: 'Sesiones'),
          Text('Este justificante no tiene sesiones registradas.',
              style: t.bodyMedium),
        ],
      );
    }
    // Agrupa por fecha (ordenadas).
    final grupos = <String, List<JustificanteSesion>>{};
    for (final s in sesiones) {
      grupos.putIfAbsent(s.fechaFalta, () => []).add(s);
    }
    final fechas = grupos.keys.toList()..sort();
    final pendientes = sesiones.where((s) => s.pendiente).length;
    // El dictamen solo tiene sentido si el tutor ya aprobó.
    final mostrarEstado = _j.tutorAprobado;
    final accionesProfesor = !_esTutor && _j.tutorAprobado;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Sesiones',
          subtitle: _j.resumenSesiones,
        ),
        for (final f in fechas) ...[
          Padding(
            padding: const EdgeInsets.only(
                top: AppSpacing.xs, bottom: AppSpacing.xxs),
            child: Semantics(
              header: true,
              child: Text(
                grupos[f]!.first.fecha != null
                    ? fechaConDiaCap(grupos[f]!.first.fecha!)
                    : f,
                style: t.titleSmall,
              ),
            ),
          ),
          for (final s in grupos[f]!)
            SesionTile(
              sesion: s,
              mostrarEstado: mostrarEstado,
              onRechazar: accionesProfesor ? () => _dictaminar(s, false) : null,
              onAplicar: accionesProfesor ? () => _dictaminar(s, true) : null,
            ),
        ],
        if (accionesProfesor && pendientes > 1) ...[
          const SizedBox(height: AppSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: SecondaryButton(
                  label: 'Rechazar todas ($pendientes)',
                  onPressed: _ocupado ? null : () => _dictaminarTodas(false),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: PrimaryButton(
                  label: 'Aplicar todas ($pendientes)',
                  onPressed: _ocupado ? null : () => _dictaminarTodas(true),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  String _fh(DateTime? d) =>
      d == null ? '' : '${fechaCorta(d)} ${horaCorta(d)}';

  Widget _timeline(BuildContext context) {
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    final scheme = Theme.of(context).colorScheme;

    final tutorColor = switch (_j.estadoTutor) {
      'aprobado' => sem.aprobado,
      'rechazado' => sem.rechazado,
      _ => sem.pendiente,
    };
    final tutorTitulo = switch (_j.estadoTutor) {
      'aprobado' => 'Aprobado por el tutor',
      'rechazado' => 'Rechazado por el tutor',
      _ => 'Revisión del tutor pendiente',
    };
    final tutorDetalle = [
      if ((_j.tutorNombre ?? '').isNotEmpty) _j.tutorNombre!,
      if (_j.fechaRevision != null) _fh(_j.fechaRevision),
    ].join(' · ');

    final total = _j.totalSesiones;
    final hechas = _j.dictaminadas;
    final String profTitulo;
    final Color profColor;
    final bool profActivo;
    if (!_j.tutorAprobado) {
      profTitulo = _j.tutorRechazado
          ? 'Dictamen de profesores: no aplica'
          : 'Dictamen de profesores: en espera del tutor';
      profColor = scheme.outline;
      profActivo = false;
    } else if (total > 0 && hechas == total) {
      profTitulo = 'Dictamen de profesores completo';
      profColor = sem.aprobado;
      profActivo = true;
    } else {
      profTitulo = 'Dictamen de profesores en curso';
      profColor = sem.pendiente;
      profActivo = true;
    }
    final profDetalle = profActivo && total > 0
        ? '$hechas de $total sesiones dictaminadas'
        : '';

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _paso(context,
                color: sem.aprobado,
                icon: Icons.send,
                titulo: 'Enviado',
                detalle: _fh(_j.fechaEnvio),
                ultimo: false),
            _paso(context,
                color: tutorColor,
                icon: switch (_j.estadoTutor) {
                  'aprobado' => Icons.check_circle,
                  'rechazado' => Icons.cancel,
                  _ => Icons.hourglass_top,
                },
                titulo: tutorTitulo,
                detalle: tutorDetalle,
                comentario: _j.tutorComentario,
                ultimo: false),
            _paso(context,
                color: profColor,
                icon: Icons.school,
                titulo: profTitulo,
                detalle: profDetalle,
                ultimo: true),
          ],
        ),
      ),
    );
  }

  Widget _paso(
    BuildContext context, {
    required Color color,
    required IconData icon,
    required String titulo,
    required String detalle,
    String? comentario,
    required bool ultimo,
  }) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 32,
            child: Column(
              children: [
                Icon(icon, size: 22, color: color),
                if (!ultimo)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      color: scheme.outlineVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: ultimo ? 0 : AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo, style: t.titleSmall),
                  if (detalle.isNotEmpty)
                    Text(detalle,
                        style: t.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant)),
                  if ((comentario ?? '').isNotEmpty)
                    Text('Comentario: $comentario',
                        style: t.bodyMedium
                            ?.copyWith(fontStyle: FontStyle.italic)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
