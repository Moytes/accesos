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

/// Bandeja de revisión de justificantes del Tutor. Filtro por defecto:
/// "Pendientes". La revisión (aprobar/rechazar) se hace en el detalle; el
/// rechazo exige motivo.
class JustificantesTutorScreen extends StatefulWidget {
  /// true: se muestra dentro de un RoleShell (sin AppBar ni SessionWrapper propios).
  final bool embedded;

  final String tutorId;
  final String? nombreTutor;

  const JustificantesTutorScreen({
    super.key,
    required this.tutorId,
    this.nombreTutor,
    this.embedded = false,
  });

  @override
  State<JustificantesTutorScreen> createState() =>
      _JustificantesTutorScreenState();
}

class _JustificantesTutorScreenState extends State<JustificantesTutorScreen> {
  final ApiService _apiService = ApiService();
  ApiResult<List<Justificante>>? _result; // null = cargando
  final Set<String> _pendientesEnvio = {}; // ids con revisión en cola offline
  String _filtroEstado = 'pendiente';

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    if (mounted) setState(() => _result = null);
    final r = await _apiService.getJustificantesByTutorResult(widget.tutorId);
    if (!mounted) return;
    setState(() => _result = r.isSuccess
        ? ApiResult.success(
            Justificante.fromJsonList(r.data ?? const []),
            fromCache: r.fromCache,
          )
        : ApiResult.failure(
            statusCode: r.statusCode,
            message: r.message,
            networkError: r.networkError,
          ));
  }

  List<Justificante> _filtrar(List<Justificante> todos) {
    if (_filtroEstado == 'todos') return todos;
    return todos.where((j) => j.estadoTutor == _filtroEstado).toList();
  }

  Future<void> _abrirDetalle(Justificante j) async {
    final r = await Navigator.of(context).push<AccionResultado>(
      MaterialPageRoute(
        builder: (_) => JustificanteDetalleScreen(
          justificante: j,
          modo: JustificanteModo.tutor,
          tutorId: widget.tutorId,
          pendienteDeEnvio: _pendientesEnvio.contains(j.id),
        ),
      ),
    );
    if (!mounted || r == null) return;
    if (r == AccionResultado.encolado) {
      setState(() => _pendientesEnvio.add(j.id));
    } else {
      await _cargar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      appBar: widget.embedded
          ? null
          : AppTopBar(
              title: 'Revisión de justificantes',
              actions: [
                AppAction(
                  icon: Icons.refresh,
                  label: 'Actualizar',
                  onPressed: _cargar,
                ),
              ],
            ),
      body: AsyncView<List<Justificante>>(
        result: _result,
        onRetry: _cargar,
        isEmpty: (_) => false,
        builder: (context, todos) {
          final items = _filtrar(todos);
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
                      _filtros(todos),
                      const SizedBox(height: AppSpacing.sm),
                      if (items.isEmpty)
                        StateMessageView(
                          icon: Icons.assignment_turned_in_outlined,
                          title: _filtroEstado == 'pendiente'
                              ? 'No hay justificantes pendientes'
                              : 'Sin justificantes en esta categoría',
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

  Widget _filtros(List<Justificante> todos) {
    int n(String e) => todos.where((j) => j.estadoTutor == e).length;
    Widget chip(String value, String label, IconData icon) => ChoiceChip(
          avatar: Icon(icon, size: 18),
          label: Text(label),
          selected: _filtroEstado == value,
          onSelected: (_) => setState(() => _filtroEstado = value),
        );
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        chip(
            'pendiente', 'Pendientes (${n('pendiente')})', Icons.hourglass_top),
        chip('aprobado', 'Aprobados', Icons.check_circle),
        chip('rechazado', 'Rechazados', Icons.cancel),
        chip('todos', 'Todos (${todos.length})', Icons.list_alt),
      ],
    );
  }

  Widget _tarjeta(Justificante j) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    final pendienteEnvio = _pendientesEnvio.contains(j.id);
    final rango = rangoFechas(j.fechasOrdenadas);
    final recibido = j.fechaEnvio;

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        label: 'Ver detalle del justificante de ${j.nombreMostrar}',
        child: InkWell(
          onTap: () => _abrirDetalle(j),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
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
                          if (j.matriculaGrupo.isNotEmpty)
                            Text(j.matriculaGrupo, style: t.bodySmall),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    chipEstadoTutor(context, j.estadoTutor),
                    if (pendienteEnvio)
                      StatusChip.custom(
                        label: 'PENDIENTE DE ENVÍO',
                        icon: Icons.cloud_upload_outlined,
                        accent: sem.pendiente,
                        textColor: sem.onStatusText,
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(j.tituloMostrar, style: t.titleSmall),
                const SizedBox(height: AppSpacing.xxs),
                Text(j.resumenSesiones, style: t.bodyMedium),
                if (rango.isNotEmpty) Text(rango, style: t.bodyMedium),
                if (j.tutorAprobado && j.totalSesiones > 0)
                  Text('Dictamen: ${j.progresoDictamen}', style: t.bodyMedium),
                if (recibido != null) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                      'Recibido: ${fechaCorta(recibido)} ${horaCorta(recibido)}',
                      style: t.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
