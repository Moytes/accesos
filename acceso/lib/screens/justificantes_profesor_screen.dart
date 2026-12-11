import 'package:flutter/material.dart';
import '../models/justificante.dart';
import '../service/api_result.dart';
import '../service/api_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/date_format.dart';
import '../ui/ui.dart';
import '../widgets/common_widgets.dart';
import '../widgets/justificante_widgets.dart';
import 'justificante_detalle_screen.dart';
import 'justificantes_acciones.dart';

/// Sesiones pendientes de dictamen del profesor: solo cuenta las sesiones de
/// las clases que imparte (`clases_del_profesor`), no las de otros profesores.
int contarDetallesPendientes(List<Map<String, dynamic>> justificantes) {
  var n = 0;
  for (final raw in justificantes) {
    final j = Justificante.fromJson(raw);
    n += j.sesionesPropias.where((s) => s.pendiente && s.id.isNotEmpty).length;
  }
  return n;
}

/// Bandeja de dictámenes del profesor (justificantes avalados por Tutoría).
/// Pestañas "Por dictaminar" e "Historial"; el filtro "Esta clase / Todas"
/// aparece cuando se abre desde el panel de una clase.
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
  ApiResult<List<Justificante>>? _pend; // null = cargando
  ApiResult<List<Justificante>>? _hist; // null = sin cargar / cargando
  bool _historial = false;
  bool _soloEstaClase = true;

  /// Dictámenes encolados offline (sesionId -> estado) que se muestran ya.
  final Map<String, String> _estadoLocal = {};

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<ApiResult<List<Justificante>>> _fetch(bool historial) async {
    try {
      final list = await _apiService.getJustificantesAprobadosByProfesor(
        widget.profesorId,
        historial: historial,
      );
      return ApiResult.success(
        Justificante.fromJsonList(list),
        fromCache: _apiService.lastDataFromCache,
      );
    } catch (e) {
      debugPrint('Error al cargar justificantes del profesor: $e');
      return ApiResult.failure(
        message: 'No se pudieron cargar los justificantes.',
        networkError: true,
      );
    }
  }

  /// Carga la pestaña activa; la otra se invalida y se carga al abrirla.
  Future<void> _cargar() async {
    final historial = _historial;
    if (mounted) {
      setState(() {
        if (historial) {
          _hist = null;
        } else {
          _pend = null;
        }
      });
    }
    final r = await _fetch(historial);
    if (!mounted) return;
    setState(() {
      if (historial) {
        _hist = r;
        _pend = null;
      } else {
        _pend = r;
        _hist = null;
      }
    });
  }

  void _cambiarTab(bool historial) {
    if (_historial == historial) return;
    setState(() => _historial = historial);
    if ((historial ? _hist : _pend) == null) _cargar();
  }

  /// Justificante acotado a las sesiones que este profesor debe ver.
  Justificante _vista(Justificante j) {
    var ses = j.sesionesPropias;
    if (widget.claseId.isNotEmpty && _soloEstaClase) {
      ses = ses.where((s) => s.claseId == widget.claseId).toList();
    }
    ses = [
      for (final s in ses)
        _estadoLocal.containsKey(s.id)
            ? s.copyWith(estadoProfesor: _estadoLocal[s.id])
            : s,
    ];
    return j.conSesiones(ses);
  }

  List<Justificante> _visibles(List<Justificante> todos, bool historial) {
    return [
      for (final j in todos.map(_vista))
        if (historial
            ? j.sesiones.any((s) => s.dictaminada)
            : j.sesiones.any((s) => s.pendiente))
          j,
    ];
  }

  Future<void> _dictaminar(
      Justificante j, JustificanteSesion s, bool aceptar) async {
    final r = await dictaminarSesion(context,
        api: _apiService, sesion: s, aceptar: aceptar);
    if (!mounted || r == null || r == AccionResultado.error) return;
    if (r == AccionResultado.encolado) {
      setState(() =>
          _estadoLocal[s.id] = aceptar ? kSesionAplicada : kSesionRechazada);
    } else {
      await _cargar();
    }
  }

  Future<void> _dictaminarTodas(Justificante j, bool aceptar) async {
    final pend = j.sesiones.where((s) => s.pendiente).toList();
    final r = await dictaminarTodas(context,
        api: _apiService, justificante: j, pendientes: pend, aceptar: aceptar);
    if (!mounted || r == null || r == AccionResultado.error) return;
    if (r == AccionResultado.encolado) {
      setState(() {
        for (final s in pend) {
          _estadoLocal[s.id] = aceptar ? kSesionAplicada : kSesionRechazada;
        }
      });
    } else {
      await _cargar();
    }
  }

  Future<void> _abrirDetalle(Justificante vista) async {
    var cambio = false;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => JustificanteDetalleScreen(
          justificante: vista,
          modo: JustificanteModo.profesor,
          onCambio: () => cambio = true,
        ),
      ),
    );
    if (mounted && cambio) await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final result = _historial ? _hist : _pend;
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
      body: AsyncView<List<Justificante>>(
        result: result,
        onRetry: _cargar,
        isEmpty: (_) => false,
        builder: (context, todos) {
          final items = _visibles(todos, _historial);
          return RefreshIndicator(
            semanticsLabel: 'Actualizar',
            onRefresh: _cargar,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                ContentFrame(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _filtros(_historial ? null : items.length),
                      const SizedBox(height: AppSpacing.sm),
                      if (items.isEmpty)
                        StateMessageView(
                          icon: Icons.assignment_turned_in_outlined,
                          title: _historial
                              ? 'Sin dictámenes en el historial'
                              : 'Sin justificantes por aplicar',
                          message: _historial
                              ? 'Aún no has dictaminado justificantes.'
                              : 'No hay justificantes avalados por Tutoría pendientes de dictamen.',
                        )
                      else
                        for (final j in items) _tarjeta(j),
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

  Widget _filtros(int? porDictaminar) {
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        ChoiceChip(
          avatar: const Icon(Icons.pending_actions, size: 18),
          label: Text(porDictaminar == null
              ? 'Por dictaminar'
              : 'Por dictaminar ($porDictaminar)'),
          selected: !_historial,
          onSelected: (_) => _cambiarTab(false),
        ),
        ChoiceChip(
          avatar: const Icon(Icons.history, size: 18),
          label: const Text('Historial'),
          selected: _historial,
          onSelected: (_) => _cambiarTab(true),
        ),
        if (widget.claseId.isNotEmpty) ...[
          ChoiceChip(
            label: const Text('Esta clase'),
            selected: _soloEstaClase,
            onSelected: (_) => setState(() => _soloEstaClase = true),
          ),
          ChoiceChip(
            label: const Text('Todas'),
            selected: !_soloEstaClase,
            onSelected: (_) => setState(() => _soloEstaClase = false),
          ),
        ],
      ],
    );
  }

  Widget _tarjeta(Justificante j) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    final pendientes = j.sesiones.where((s) => s.pendiente).toList();
    final tutor = (j.tutorNombre ?? '').isNotEmpty ? j.tutorNombre! : 'Tutoría';
    final avalFecha = j.fechaRevision;
    final aval = [
      'Aval de $tutor',
      if (avalFecha != null) fechaCorta(avalFecha),
    ].join(' · ');
    final comentario = j.tutorComentario ?? '';

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              button: true,
              label: 'Ver detalle del justificante de ${j.nombreMostrar}',
              child: InkWell(
                onTap: () => _abrirDetalle(j),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AlumnoAvatar(j),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(j.nombreMostrar,
                                  style: t.titleMedium
                                      ?.copyWith(color: scheme.primary)),
                              if (j.matricula.isNotEmpty)
                                Text('Matrícula: ${j.matricula}',
                                    style: t.bodySmall),
                              if (j.grupo.isNotEmpty)
                                Text('Grupo: ${j.grupo}', style: t.bodySmall),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    StatusChip.custom(
                      label: aval,
                      icon: Icons.verified,
                      accent: sem.aprobado,
                      textColor: scheme.primary,
                    ),
                    if (comentario.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text('Tutoría: $comentario',
                          style: t.bodyMedium
                              ?.copyWith(fontStyle: FontStyle.italic)),
                    ],
                    const Divider(height: AppSpacing.lg),
                    Text(j.tituloMostrar, style: t.titleSmall),
                    if (j.asunto.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xxs),
                      Text(j.asunto,
                          style: t.bodyMedium,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text('Sesiones de tus clases', style: t.labelLarge),
            const SizedBox(height: AppSpacing.xs),
            for (final s in j.sesiones)
              SesionTile(
                sesion: s,
                mostrarFecha: true,
                onRechazar: () => _dictaminar(j, s, false),
                onAplicar: () => _dictaminar(j, s, true),
              ),
            if (pendientes.length > 1) ...[
              const SizedBox(height: AppSpacing.xxs),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: SecondaryButton(
                      label: 'Rechazar todas (${pendientes.length})',
                      onPressed: () => _dictaminarTodas(j, false),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: PrimaryButton(
                      label: 'Aplicar todas (${pendientes.length})',
                      onPressed: () => _dictaminarTodas(j, true),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
