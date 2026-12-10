import 'package:flutter/material.dart';
import '../service/api_result.dart';
import '../service/api_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/ui.dart';
import '../widgets/common_widgets.dart';

/// Detalles de justificante pendientes de dictamen del profesor (todas las clases).
int contarDetallesPendientes(List<Map<String, dynamic>> justificantes) {
  var n = 0;
  for (final j in justificantes) {
    final detalles = j['detalles'];
    if (detalles is! List) continue;
    for (final d in detalles) {
      if (d is! Map) continue;
      final est = (d['estado_profesor'] ?? d['estadoProfesor'] ?? 'pendiente')
          .toString();
      if (est == 'pendiente' && (d['id']?.toString() ?? '').isNotEmpty) n++;
    }
  }
  return n;
}

JustificanteEstado _estadoDe(String est) => switch (est) {
      'aplicado' => JustificanteEstado.aprobado,
      'rechazado' => JustificanteEstado.rechazado,
      _ => JustificanteEstado.pendiente,
    };

/// Bandeja de dictámenes del profesor (justificantes avalados por Tutoría).
class JustificantesProfesorScreen extends StatefulWidget {
  final String profesorId;
  final String materiaNombre;
  final String grupo;
  final String claseId;

  /// true: dentro del panel de clase (sin AppBar ni SessionWrapper propios).
  final bool embedded;

  const JustificantesProfesorScreen({
    super.key,
    required this.profesorId,
    required this.materiaNombre,
    required this.grupo,
    required this.claseId,
    this.embedded = false,
  });

  @override
  State<JustificantesProfesorScreen> createState() =>
      _JustificantesProfesorScreenState();
}

class _JustificantesProfesorScreenState
    extends State<JustificantesProfesorScreen> {
  final ApiService _apiService = ApiService();
  ApiResult<List<Map<String, dynamic>>>? _result; // null = cargando
  bool _soloEstaClase = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    if (mounted) setState(() => _result = null);
    try {
      final list = await _apiService.getJustificantesAprobadosByProfesor(
        widget.profesorId,
      );
      if (!mounted) return;
      setState(() => _result = ApiResult.success(
            list,
            fromCache: _apiService.lastDataFromCache,
          ));
    } catch (e) {
      debugPrint('Error al cargar justificantes del profesor: $e');
      if (!mounted) return;
      setState(() => _result = ApiResult.failure(
            message: 'No se pudieron cargar los justificantes.',
            networkError: true,
          ));
    }
  }

  List<Map<String, dynamic>> _filtrar(List<Map<String, dynamic>> todos) {
    if (!_soloEstaClase || widget.claseId.isEmpty) return todos;
    return todos.where((j) {
      final detalles = j['detalles'];
      if (detalles is List) {
        return detalles.any(
          (d) =>
              d is Map &&
              (d['clase_id']?.toString() == widget.claseId ||
                  d['materia_id']?.toString() == widget.claseId),
        );
      }
      final cids = j['clase_ids'] ?? j['claseIds'];
      if (cids is List) {
        return cids.map((e) => e.toString()).contains(widget.claseId);
      }
      return true;
    }).toList();
  }

  Future<String?> _pedirComentario(bool aceptar) async {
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

  void _aviso(String texto, {bool error = false}) {
    final scheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(texto),
        backgroundColor: error ? scheme.error : null,
      ),
    );
  }

  Future<void> _dictaminarDetalle(
    Map<String, dynamic> detalle,
    bool aceptar,
  ) async {
    final comentario = await _pedirComentario(aceptar);
    if (comentario == null || !mounted) return;

    final detalleId = detalle['id']?.toString() ?? '';
    final r = await _apiService.dictaminarDetalleJustificanteResult(
      detalleId: detalleId,
      estadoProfesor: aceptar ? 'aplicado' : 'rechazado',
      comentario: comentario,
    );
    if (!mounted) return;

    if (r.isSuccess || r.isPending) {
      final queued = r.isPending;
      _aviso(
        queued
            ? 'Pendiente de envío: el dictamen se enviará al conectarse.'
            : (aceptar
                ? 'Asistencia marcada como justificada.'
                : 'Detalle rechazado.'),
      );
      if (queued) {
        setState(() {
          detalle['estado_profesor'] = aceptar ? 'aplicado' : 'rechazado';
        });
      } else {
        await _cargar();
      }
    } else {
      _aviso(r.userMessage, error: true);
    }
  }

  Future<void> _aplicarGeneral(Map<String, dynamic> j, bool aceptar) async {
    final comentario = await _pedirComentario(aceptar);
    if (comentario == null || !mounted) return;

    final rawFechas = j['fechas_faltas'] ?? j['fechasFaltas'];
    final fechas = rawFechas is List
        ? rawFechas.map((e) => e.toString()).toList()
        : (rawFechas?.toString() ?? '')
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();

    final cidsRaw = j['clase_ids'] ?? j['claseIds'];
    final claseIds = cidsRaw is List
        ? cidsRaw.map((e) => e.toString()).toList()
        : [widget.claseId];

    final r = await _apiService.aplicarJustificanteGeneralResult(
      justificanteId: j['id']?.toString() ?? '',
      userId: (j['user_id'] ?? j['userId'] ?? '').toString(),
      claseIds: claseIds,
      fechas: fechas,
      aceptado: aceptar,
      comentario: comentario,
    );
    if (!mounted) return;

    if (r.isSuccess || r.isPending) {
      final queued = r.isPending;
      _aviso(
        queued
            ? 'Pendiente de envío: el dictamen se aplicará al reconectar.'
            : (aceptar
                ? 'Justificación aplicada a la asistencia.'
                : 'Justificación marcada como no aceptada.'),
      );
      if (!queued) await _cargar();
    } else {
      _aviso(r.userMessage, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      appBar: widget.embedded
          ? null
          : AppTopBar(
              title: 'Justificantes por dictaminar',
              subtitle: '${widget.materiaNombre} · Grupo ${widget.grupo}',
              actions: [
                AppAction(
                  icon: Icons.refresh,
                  label: 'Actualizar',
                  onPressed: _cargar,
                ),
              ],
            ),
      body: AsyncView<List<Map<String, dynamic>>>(
        result: _result,
        onRetry: _cargar,
        isEmpty: (_) => false,
        builder: (context, todos) {
          final items = _filtrar(todos);
          return RefreshIndicator(
            onRefresh: _cargar,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                ContentFrame(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.claseId.isNotEmpty) _filtros(todos.length),
                      const SizedBox(height: AppSpacing.sm),
                      if (items.isEmpty)
                        const StateMessageView(
                          icon: Icons.assignment_turned_in_outlined,
                          title: 'Sin justificantes por aplicar',
                          message:
                              'No hay justificantes avalados por Tutoría pendientes de dictamen.',
                        )
                      else
                        for (final j in items) _buildCard(j),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    return widget.embedded ? scaffold : SessionWrapper(child: scaffold);
  }

  Widget _filtros(int total) {
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        ChoiceChip(
          label: const Text('Esta clase'),
          selected: _soloEstaClase,
          onSelected: (_) => setState(() => _soloEstaClase = true),
        ),
        ChoiceChip(
          label: Text('Todas ($total)'),
          selected: !_soloEstaClase,
          onSelected: (_) => setState(() => _soloEstaClase = false),
        ),
      ],
    );
  }

  Widget _buildCard(Map<String, dynamic> j) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final alumno =
        (j['alumno_nombre'] ?? j['alumnoNombre'] ?? 'Alumno').toString();
    final matricula = (j['matricula'] ?? '').toString();
    final titulo = (j['titulo'] ?? 'Justificante').toString();
    final asunto = (j['asunto'] ?? '').toString();
    final comentarioTutor =
        (j['comentario_tutor'] ?? j['comentarioTutor'] ?? '').toString();
    final rawUrls =
        (j['imagenes_urls'] ?? j['imagenesUrls'] ?? j['evidencia_url'] ?? '')
            .toString();
    final rawDetalles = j['detalles'];
    final detalles = rawDetalles is List
        ? rawDetalles
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .where(
              (d) =>
                  !_soloEstaClase ||
                  widget.claseId.isEmpty ||
                  d['clase_id']?.toString() == widget.claseId,
            )
            .toList()
        : <Map<String, dynamic>>[];

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: scheme.primary,
                  child: Text(
                    alumno.isNotEmpty ? alumno[0].toUpperCase() : 'A',
                    style: TextStyle(color: scheme.onPrimary),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(alumno,
                          style:
                              t.titleMedium?.copyWith(color: scheme.primary)),
                      if (matricula.isNotEmpty)
                        Text('Matrícula: $matricula', style: t.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            StatusChip.custom(
              label: 'Aval de Tutoría',
              icon: Icons.verified,
              accent: (Theme.of(context).extension<AppSemanticColors>() ??
                      AppSemanticColors.light)
                  .aprobado,
              textColor: scheme.primary,
            ),
            const Divider(height: AppSpacing.lg),
            Text(titulo, style: t.titleMedium),
            if (asunto.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(asunto, style: t.bodyMedium),
            ],
            if (comentarioTutor.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text('Tutoría: $comentarioTutor',
                  style: t.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
            ],
            if (rawUrls.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              EvidencePreviewStrip(rawUrlsCsv: rawUrls),
            ],
            if (detalles.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text('Sesiones incluidas', style: t.labelLarge),
              const SizedBox(height: AppSpacing.xs),
              for (final d in detalles) _detalle(d),
            ] else ...[
              const SizedBox(height: AppSpacing.sm),
              _acciones(
                onRechazar: () => _aplicarGeneral(j, false),
                onAplicar: () => _aplicarGeneral(j, true),
                rechazar: 'No aplicar',
                aplicar: 'Aplicar en clase',
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _detalle(Map<String, dynamic> d) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final est =
        (d['estado_profesor'] ?? d['estadoProfesor'] ?? 'pendiente').toString();
    final mat =
        (d['materia_nombre'] ?? d['materiaNombre'] ?? widget.materiaNombre)
            .toString();
    final fecha = (d['fecha_falta'] ?? d['fechaFalta'] ?? '').toString();
    final hasId = (d['id']?.toString() ?? '').isNotEmpty;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('$mat · $fecha', style: t.labelLarge),
              StatusChip.justificanteOf(context, _estadoDe(est)),
            ],
          ),
          if (est == 'pendiente' && hasId) ...[
            const SizedBox(height: AppSpacing.xs),
            _acciones(
              onRechazar: () => _dictaminarDetalle(d, false),
              onAplicar: () => _dictaminarDetalle(d, true),
              rechazar: 'Rechazar',
              aplicar: 'Aplicar justificación',
            ),
          ],
        ],
      ),
    );
  }

  Widget _acciones({
    required VoidCallback onRechazar,
    required VoidCallback onAplicar,
    required String rechazar,
    required String aplicar,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: SecondaryButton(label: rechazar, onPressed: onRechazar),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: PrimaryButton(label: aplicar, onPressed: onAplicar),
        ),
      ],
    );
  }
}
