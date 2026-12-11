import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../service/api_result.dart';
import '../service/api_service.dart';
import '../service/app_permissions_service.dart';
import '../service/connectivity_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/date_format.dart';
import '../ui/evidence.dart';
import '../ui/ui.dart';
import '../widgets/common_widgets.dart';

/// Lista de justificantes del Alumno con filtros por estado y acción "Nuevo".
class JustificantesAlumnoScreen extends StatefulWidget {
  /// true: se muestra dentro de un RoleShell (sin AppBar ni SessionWrapper propios).
  final bool embedded;

  final String userId;

  const JustificantesAlumnoScreen({
    super.key,
    required this.userId,
    this.embedded = false,
  });

  @override
  State<JustificantesAlumnoScreen> createState() =>
      _JustificantesAlumnoScreenState();
}

class _JustificantesAlumnoScreenState extends State<JustificantesAlumnoScreen> {
  final ApiService _apiService = ApiService();
  ApiResult<List<Map<String, dynamic>>>? _result; // null = cargando
  String _filtroEstado = 'todos';

  @override
  void initState() {
    super.initState();
    _cargarJustificantes();
  }

  Future<void> _cargarJustificantes() async {
    if (mounted) setState(() => _result = null);
    try {
      final list = await _apiService.getJustificantesByAlumno(widget.userId);
      if (!mounted) return;
      setState(() => _result = ApiResult.success(
            list,
            fromCache: _apiService.lastDataFromCache,
            message: 'Mostrando historial guardado localmente.',
          ));
    } catch (e) {
      debugPrint('Error al cargar justificantes: $e');
      if (!mounted) return;
      setState(() => _result = ApiResult.failure(
            message: 'No se pudieron cargar tus justificantes.',
            networkError: true,
          ));
    }
  }

  Future<void> _nuevo() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CrearJustificanteScreen(userId: widget.userId),
      ),
    );
    if (created == true) _cargarJustificantes();
  }

  List<Map<String, dynamic>> _filtrar(List<Map<String, dynamic>> all) {
    if (_filtroEstado == 'todos') return all;
    return all.where((j) {
      // Mismo agrupamiento que el chip: 'aplicado' cuenta como aprobado y
      // 'rechazado_profesor' como rechazado.
      final estado =
          _estadoJustificante((j['estado'] ?? 'pendiente').toString());
      return estado == _estadoJustificante(_filtroEstado);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      appBar: widget.embedded
          ? null
          : AppTopBar(
              title: 'Mis justificantes',
              actions: [
                AppAction(
                  icon: Icons.refresh,
                  label: 'Actualizar',
                  onPressed: _cargarJustificantes,
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _nuevo,
        icon: const Icon(Icons.add),
        label: const Text('Nuevo'),
      ),
      body: AsyncView<List<Map<String, dynamic>>>(
        result: _result,
        onRetry: _cargarJustificantes,
        emptyIcon: Icons.assignment_outlined,
        emptyTitle: 'Aún no tienes justificantes',
        emptyMessage: 'Cuando faltes, puedes enviar uno desde aquí.',
        emptyActionLabel: 'Nuevo justificante',
        onEmptyAction: _nuevo,
        builder: (context, all) {
          final items = _filtrar(all);
          return RefreshIndicator(
            semanticsLabel: 'Actualizar',
            onRefresh: _cargarJustificantes,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                ContentFrame(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _filtros(),
                      const SizedBox(height: AppSpacing.sm),
                      if (items.isEmpty)
                        const StateMessageView(
                          icon: Icons.filter_alt_off_outlined,
                          title: 'Sin justificantes en esta categoría',
                        )
                      else
                        for (final j in items) _JustificanteCard(j: j),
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

  Widget _filtros() {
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
        chip('todos', 'Todos', Icons.list_alt),
        chip('pendiente', 'En revisión', Icons.hourglass_top),
        chip('aprobado', 'Aprobados', Icons.check_circle),
        chip('rechazado', 'Rechazados', Icons.cancel),
      ],
    );
  }
}

JustificanteEstado _estadoJustificante(String raw) {
  switch (raw.toLowerCase()) {
    case 'aprobado':
    case 'aplicado':
      return JustificanteEstado.aprobado;
    case 'rechazado':
    case 'rechazado_profesor':
      return JustificanteEstado.rechazado;
    default:
      return JustificanteEstado.pendiente;
  }
}

class _JustificanteCard extends StatelessWidget {
  const _JustificanteCard({required this.j});

  final Map<String, dynamic> j;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final estado = (j['estado'] ?? 'pendiente').toString();
    final titulo = (j['titulo'] ?? 'Justificante de inasistencia').toString();
    final asunto = (j['asunto'] ?? '').toString();
    final comentarioTutor = (j['tutor_comentario'] ??
            j['tutorComentario'] ??
            j['comentario_tutor'] ??
            j['comentarioTutor'] ??
            '')
        .toString();
    final rawUrls = evidenciaCsv(j);

    final rawFechas = j['fechas_faltas'] ?? j['fechasFaltas'];
    final List<String> fechas = rawFechas is List
        ? rawFechas.map((e) => e.toString()).toList()
        : (rawFechas?.toString() ?? '')
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();

    final rawDetalles = j['detalles'];
    final List<Map<String, dynamic>> detalles = rawDetalles is List
        ? rawDetalles
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : const [];
    final enviado = parseFechaLocal(j['fecha_envio'] ??
        j['fechaEnvio'] ??
        j['created_at'] ??
        j['createdAt']);

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titulo, style: t.titleMedium?.copyWith(color: scheme.primary)),
            const SizedBox(height: AppSpacing.xs),
            StatusChip.justificanteOf(context, _estadoJustificante(estado)),
            if (asunto.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(asunto, style: t.bodyMedium),
            ],
            if (fechas.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final f in fechas)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Text(f,
                          style: t.labelSmall?.copyWith(color: scheme.primary)),
                    ),
                ],
              ),
            ],
            if (detalles.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text('Dictamen por materia', style: t.labelLarge),
              const SizedBox(height: AppSpacing.xxs),
              for (final d in detalles) _detalle(context, d),
            ],
            if (comentarioTutor.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Text('Comentario de Tutoría: $comentarioTutor',
                    style: t.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
              ),
            ],
            if (rawUrls.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              EvidencePreviewStrip(rawUrlsCsv: rawUrls),
            ],
            if (enviado != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text('Enviado: ${fechaCorta(enviado)}',
                  style: t.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _detalle(BuildContext context, Map<String, dynamic> d) {
    final t = Theme.of(context).textTheme;
    final mat =
        (d['materia'] ?? d['materia_nombre'] ?? d['materiaNombre'] ?? 'Materia')
            .toString();
    final estProf =
        (d['estado_profesor'] ?? d['estadoProfesor'] ?? 'pendiente').toString();
    final commProf = (d['profesor_comentario'] ??
            d['profesorComentario'] ??
            d['comentario_profesor'] ??
            d['comentarioProfesor'] ??
            '')
        .toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Wrap(
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xxs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          StatusChip.justificanteOf(context, _estadoJustificante(estProf)),
          Text(
            '$mat (${d['fecha_falta'] ?? d['fechaFalta'] ?? ''})${commProf.isNotEmpty ? ' · $commProf' : ''}',
            style: t.bodyMedium,
          ),
        ],
      ),
    );
  }
}

/// Formulario por pasos: faltas -> motivo -> evidencia -> confirmar.
class CrearJustificanteScreen extends StatefulWidget {
  final String userId;

  /// Fecha (yyyy-MM-dd) a preseleccionar (viene de "Justificar" en el detalle).
  final String? initialFecha;

  const CrearJustificanteScreen({
    super.key,
    required this.userId,
    this.initialFecha,
  });

  @override
  State<CrearJustificanteScreen> createState() =>
      _CrearJustificanteScreenState();
}

class _CrearJustificanteScreenState extends State<CrearJustificanteScreen> {
  static const _pasos = ['Faltas', 'Motivo', 'Evidencia', 'Confirmar'];

  final ApiService _apiService = ApiService();
  final ConnectivityService _connectivity = ConnectivityService();
  final _formKey = GlobalKey<FormState>();
  final _tituloCtrl = TextEditingController();
  final _asuntoCtrl = TextEditingController();

  int _paso = 0;
  ApiResult<List<Map<String, dynamic>>>? _faltas; // null = cargando
  final Set<String> _fechasSeleccionadas = {};
  final List<PickedAttachment> _adjuntos = [];
  bool _isSubmitting = false;

  /// Mensaje de validación/errores del paso actual (inline: un SnackBar
  /// taparía la barra de acciones fija).
  String? _errorPaso;

  @override
  void initState() {
    super.initState();
    _cargarFaltas();
  }

  @override
  void dispose() {
    _tituloCtrl.dispose();
    _asuntoCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarFaltas() async {
    if (mounted) setState(() => _faltas = null);
    try {
      final list = await _apiService.getFaltasAgrupadasPorFecha(widget.userId);
      if (!mounted) return;
      setState(() {
        _faltas = ApiResult.success(list);
        final inicial = widget.initialFecha;
        if (inicial != null &&
            list.any((f) => f['fecha']?.toString() == inicial)) {
          _fechasSeleccionadas.add(inicial);
        }
      });
    } catch (e) {
      debugPrint('Error al cargar faltas: $e');
      if (!mounted) return;
      setState(() => _faltas = ApiResult.failure(
            message: 'No se pudieron cargar tus faltas.',
            networkError: true,
          ));
    }
  }

  Future<void> _agregarEvidencia() async {
    final nuevos = await AppPermissionsService.showAttachmentPickerSheet(
      context,
      allowPdf: true,
      allowMultiple: true,
      title: 'Adjuntar receta, constancia o evidencia',
    );
    if (nuevos.isEmpty || !mounted) return;

    setState(() {
      for (final item in nuevos) {
        if (_adjuntos.length >= 5) break;
        _adjuntos.add(item);
      }
    });
  }

  void _aviso(String texto, {bool error = false}) {
    setState(() => _errorPaso = texto);
  }

  void _siguiente() {
    setState(() => _errorPaso = null);
    if (_paso == 0 && _fechasSeleccionadas.isEmpty) {
      _aviso('Selecciona al menos una fecha con falta a justificar.');
      return;
    }
    if (_paso == 1 && !_formKey.currentState!.validate()) return;
    if (_paso < _pasos.length - 1) {
      setState(() => _paso++);
    } else {
      _enviar();
    }
  }

  void _atras() {
    setState(() => _errorPaso = null);
    if (_paso == 0) {
      Navigator.maybePop(context);
    } else {
      setState(() => _paso--);
    }
  }

  Future<void> _enviar() async {
    if (_fechasSeleccionadas.isEmpty) {
      _aviso('Selecciona al menos una fecha con falta a justificar.');
      return;
    }

    if (!_connectivity.isOnline.value) {
      _aviso(
        'Necesitas conexión a internet para subir tus evidencias y registrar el justificante.',
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final claseIdsSet = <String>{};
    for (final f in _faltas?.data ?? const <Map<String, dynamic>>[]) {
      final fecha = f['fecha']?.toString() ?? '';
      if (_fechasSeleccionadas.contains(fecha)) {
        final cids = f['claseIds'];
        if (cids is List) {
          for (final id in cids) {
            if (id.toString().isNotEmpty) claseIdsSet.add(id.toString());
          }
        }
      }
    }

    final uploadedUrls = <String>[];
    for (final adj in _adjuntos) {
      final url = await _apiService.uploadJustificanteImage(
        adj.bytes,
        adj.fileName,
        widget.userId,
      );
      if (url != null && url.isNotEmpty) {
        uploadedUrls.add(url);
      } else {
        if (!mounted) return;
        setState(() => _isSubmitting = false);
        _aviso(
          _apiService.lastError ??
              'Error subiendo el archivo "${adj.fileName}".',
          error: true,
        );
        return;
      }
    }

    final created = await _apiService.crearJustificanteGeneral(
      userId: widget.userId,
      titulo: _tituloCtrl.text.trim(),
      asunto: _asuntoCtrl.text.trim(),
      fechasFaltas: _fechasSeleccionadas.toList(),
      claseIds: claseIdsSet.toList(),
      imagenesUrls: uploadedUrls,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (created != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Justificante enviado correctamente a Tutoría.'),
        ),
      );
      Navigator.pop(context, true);
    } else {
      _aviso(
        _apiService.lastError ?? 'No se pudo enviar el justificante.',
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ultimo = _paso == _pasos.length - 1;
    return SessionWrapper(
      child: Scaffold(
        appBar: AppTopBar(
          title: 'Nuevo justificante',
          subtitle: 'Paso ${_paso + 1} de ${_pasos.length} · ${_pasos[_paso]}',
        ),
        body: Column(
          children: [
            Semantics(
              label: 'Paso ${_paso + 1} de ${_pasos.length}',
              child: LinearProgressIndicator(
                value: (_paso + 1) / _pasos.length,
                minHeight: 6,
              ),
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: ContentFrame(
                    form: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            '${_paso + 1}. ${_titulosPaso[_paso]}',
                            style: t.titleMedium,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _contenidoPaso(context),
                        if (_errorPaso != null) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Semantics(
                            liveRegion: true,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.error_outline,
                                    color: Theme.of(context).colorScheme.error),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(
                                  child: Text(_errorPaso!,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .primary,
                                              fontWeight: FontWeight.w600)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Barra de acciones fija (queda sobre el teclado: el cuerpo se
            // redimensiona con viewInsets).
            Material(
              elevation: 8,
              color: Theme.of(context).colorScheme.surface,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Row(
                    children: [
                      Expanded(
                        child: SecondaryButton(
                          label: _paso == 0 ? 'Cancelar' : 'Atrás',
                          onPressed: _isSubmitting ? null : _atras,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        flex: 2,
                        child: PrimaryButton(
                          label: ultimo ? 'Enviar justificante' : 'Siguiente',
                          icon: ultimo ? Icons.send : Icons.arrow_forward,
                          loading: _isSubmitting,
                          onPressed: _siguiente,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const _titulosPaso = [
    'Fechas de inasistencia',
    'Motivo y descripción',
    'Evidencias (foto, galería o PDF)',
    'Confirma tu justificante',
  ];

  Widget _contenidoPaso(BuildContext context) {
    switch (_paso) {
      case 0:
        return _pasoFaltas(context);
      case 1:
        return _pasoMotivo();
      case 2:
        return _pasoEvidencia(context);
      default:
        return _pasoConfirmar(context);
    }
  }

  Widget _pasoFaltas(BuildContext context) {
    // AsyncView necesita altura acotada: se muestra con SizedBox.
    final r = _faltas;
    if (r == null) {
      return const SizedBox(
        height: 240,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (!r.isSuccess) {
      return StateMessageView(
        icon: Icons.cloud_off_rounded,
        title: 'No se pudo cargar',
        message: r.userMessage,
        isError: true,
        titleColor: Theme.of(context).colorScheme.primary,
        onRetry: _cargarFaltas,
      );
    }
    final faltas = r.data ?? const <Map<String, dynamic>>[];
    if (faltas.isEmpty) {
      return const StateMessageView(
        icon: Icons.check_circle_outline,
        title: 'No tienes faltas pendientes por justificar',
      );
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < faltas.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            _tileFalta(faltas[i]),
          ],
        ],
      ),
    );
  }

  Widget _tileFalta(Map<String, dynamic> item) {
    final fecha = item['fecha']?.toString() ?? '';
    final materias = List<String>.from(item['materias'] ?? const []);
    final selected = _fechasSeleccionadas.contains(fecha);
    return CheckboxListTile(
      value: selected,
      title: Text(fecha),
      subtitle: Text(materias.join(', ')),
      onChanged: (val) => setState(() {
        if (val == true) {
          _fechasSeleccionadas.add(fecha);
        } else {
          _fechasSeleccionadas.remove(fecha);
        }
      }),
    );
  }

  Widget _pasoMotivo() {
    return Column(
      children: [
        AppTextField(
          label: 'Título / motivo breve',
          hint: 'Ej. Consulta médica IMSS',
          controller: _tituloCtrl,
          textInputAction: TextInputAction.next,
          validator: (v) => (v == null || v.trim().length < 4)
              ? 'Ingresa un título válido'
              : null,
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Descripción detallada',
          hint: 'Explica el motivo de la inasistencia...',
          controller: _asuntoCtrl,
          maxLines: 4,
          keyboardType: TextInputType.multiline,
          validator: (v) => (v == null || v.trim().length < 8)
              ? 'Describe brevemente la situación'
              : null,
        ),
      ],
    );
  }

  Widget _pasoEvidencia(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Opcional. La app solicitará permiso para cámara o archivos al seleccionar tu comprobante. ${_adjuntos.length}/5 adjuntos.',
          style: t.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (_adjuntos.isNotEmpty)
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (var idx = 0; idx < _adjuntos.length; idx++)
                _miniatura(context, idx),
            ],
          ),
        const SizedBox(height: AppSpacing.sm),
        SecondaryButton(
          label: 'Adjuntar foto o PDF',
          icon: Icons.attach_file,
          onPressed: _adjuntos.length >= 5 ? null : _agregarEvidencia,
        ),
      ],
    );
  }

  Widget _miniatura(BuildContext context, int idx) {
    final adj = _adjuntos[idx];
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 96,
      child: Column(
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: scheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: adj.isPdf
                ? Icon(Icons.picture_as_pdf, color: scheme.error, size: 36)
                : Image.memory(Uint8List.fromList(adj.bytes),
                    fit: BoxFit.cover),
          ),
          Text(adj.fileName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall),
          IconButton(
            tooltip: 'Quitar ${adj.fileName}',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => setState(() => _adjuntos.removeAt(idx)),
          ),
        ],
      ),
    );
  }

  Widget _pasoConfirmar(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    final fechas = _fechasSeleccionadas.toList()..sort();
    Widget fila(String k, String v) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(k, style: t.labelLarge),
              Text(v, style: t.bodyLarge),
            ],
          ),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            fila('Fechas a justificar', fechas.join(', ')),
            fila('Título', _tituloCtrl.text.trim()),
            fila('Descripción', _asuntoCtrl.text.trim()),
            fila(
                'Evidencias',
                _adjuntos.isEmpty
                    ? 'Sin evidencias'
                    : '${_adjuntos.length} archivo(s)'),
            Row(
              children: [
                Icon(Icons.info_outline, color: sem.justificado),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Se enviará a Tutoría para su revisión. Necesitas conexión a internet.',
                    style: t.bodyMedium,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
