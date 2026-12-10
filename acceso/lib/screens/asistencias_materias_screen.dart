import 'package:flutter/material.dart';
import '../models/tema_clase.dart';
import '../service/api_result.dart';
import '../service/api_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/date_format.dart';
import '../ui/ui.dart';
import '../widgets/common_widgets.dart';
import '../widgets/lista_asistencia_dialog.dart';
import 'ficha_alumno_lectura_screen.dart';
import 'qralumnos.dart';
import 'temas_clase_screen.dart';

/// Datos de la tabla de asistencias de una clase.
class _TablaData {
  _TablaData({
    required this.alumnos,
    required this.fechas,
    required this.asistencias,
    required this.temas,
  });

  final List<Map<String, dynamic>> alumnos;
  final List<String> fechas;
  final Map<String, Map<String, String>> asistencias;
  final Map<String, TemaClase> temas;
}

/// Tabla de asistencia de una clase.
/// - compact (<600): vista por fecha (selector de fechas + SegmentedButton P/R/F).
/// - medium (600-839): vista por fecha en dos columnas.
/// - expanded (>=840): tabla con la columna Alumno anclada ([ResponsiveTable]).
/// - [soloLectura] (Tutor): sin edición, sin QR, sin captura de temas.
class AsistenciasMateriasScreen extends StatefulWidget {
  final String claseId;
  final String nombreMateria;
  final String grupo;

  /// Modo solo lectura (Tutor): sin edición de celdas, sin QR ni captura de temas.
  final bool soloLectura;

  /// Reservación de salón vinculada, si la app la conoce (se envía en el PATCH).
  final String? reservacionId;

  /// true: dentro del panel de clase (sin AppBar ni SessionWrapper propios).
  final bool embedded;

  const AsistenciasMateriasScreen({
    super.key,
    required this.claseId,
    required this.nombreMateria,
    required this.grupo,
    this.soloLectura = false,
    this.reservacionId,
    this.embedded = false,
  });

  @override
  State<AsistenciasMateriasScreen> createState() =>
      _AsistenciasMateriasScreenState();
}

class _AsistenciasMateriasScreenState extends State<AsistenciasMateriasScreen> {
  final ApiService _apiService = ApiService();
  ApiResult<_TablaData>? _result; // null = cargando
  final Set<String> _pendientes = {}; // celdas "uid|fecha" en cola offline
  int _fechaIdx = 0;

  @override
  void initState() {
    super.initState();
    _cargarTabla();
  }

  String _soloFecha(String raw) =>
      raw.length >= 10 ? raw.substring(0, 10) : raw;

  Future<void> _cargarTabla() async {
    if (mounted) setState(() => _result = null);
    final tablaFuture = _apiService.getAsistenciasTablaResult(widget.claseId);
    final temasFuture = _apiService.getTemasClase(widget.claseId);
    final tablaRes = await tablaFuture;
    final temasRes = await temasFuture;
    if (!mounted) return;

    final data = tablaRes.data;
    if (data == null) {
      setState(() => _result = ApiResult.failure(
            statusCode: tablaRes.statusCode,
            message: tablaRes.message,
            networkError: tablaRes.networkError,
          ));
      return;
    }

    final rawAsist = (data['asistencias'] as Map?) ?? const {};
    final parsed = <String, Map<String, String>>{};
    rawAsist.forEach((uid, mapa) {
      if (mapa is Map) {
        parsed[uid.toString()] = mapa.map(
          (k, v) => MapEntry(k.toString(), v.toString()),
        );
      }
    });
    final temas = <String, TemaClase>{};
    for (final t in temasRes.data ?? const <TemaClase>[]) {
      temas[t.fecha] = t;
    }
    final fechas = List<String>.from(data['fechas'] as List? ?? const []);
    setState(() {
      _fechaIdx = _fechaIdx.clamp(0, fechas.isEmpty ? 0 : fechas.length - 1);
      _result = ApiResult.success(
        _TablaData(
          alumnos: List<Map<String, dynamic>>.from(
            data['alumnos'] as List? ?? const [],
          ),
          fechas: fechas,
          asistencias: parsed,
          temas: temas,
        ),
        fromCache: tablaRes.fromCache,
      );
    });
  }

  // ── Estados ─────────────────────────────────────────────────────────────
  String _codigo(String? estado) {
    switch ((estado ?? '').trim().toLowerCase()) {
      case 'presente':
        return 'P';
      case 'retardo':
        return 'R';
      case 'justificado':
      case 'justificada':
        return 'J';
      case 'falta':
      case 'ausente':
        return 'F';
      default:
        return '-';
    }
  }

  AsistenciaEstado? _estado(String? raw) => switch (_codigo(raw)) {
        'P' => AsistenciaEstado.presente,
        'R' => AsistenciaEstado.retardo,
        'J' => AsistenciaEstado.justificado,
        'F' => AsistenciaEstado.falta,
        _ => null,
      };

  Color _acento(String code, AppSemanticColors sem, ColorScheme scheme) =>
      switch (code) {
        'P' => sem.presenteText,
        'R' => sem.retardoAccent,
        'J' => sem.justificado,
        'F' => sem.faltaAccent,
        _ => scheme.outline,
      };

  double _porcentaje(_TablaData d, String uid) {
    final mapa = d.asistencias[uid] ?? const {};
    var reg = 0;
    var score = 0.0;
    for (final f in d.fechas) {
      final c = _codigo(mapa[f]);
      if (c != '-') {
        reg++;
        if (c == 'P' || c == 'J') score += 1;
        if (c == 'R') score += 0.5;
      }
    }
    return reg > 0 ? (score / reg) * 100.0 : 100.0;
  }

  // ── Acciones ────────────────────────────────────────────────────────────
  Future<void> _editarTema(_TablaData d, String fecha) async {
    if (widget.soloLectura) return;
    final iso = _soloFecha(fecha);
    final existente = d.temas[iso];
    final ultima = d.temas.isEmpty
        ? 1
        : (d.temas.values.toList()..sort((x, y) => y.fecha.compareTo(x.fecha)))
            .first
            .unidad;
    final ok = await mostrarDialogoTema(
      context,
      claseId: widget.claseId,
      fecha: DateTime.tryParse(iso),
      existente: existente,
      unidadSugerida: ultima,
    );
    if (ok && mounted) {
      _aviso('Tema guardado.');
      await _cargarTabla();
    }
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

  String _mensajeEdicion(ApiResult<void> r) {
    if (r.isForbidden) {
      return 'No tienes permiso para editar esta asistencia: solo el profesor de la clase puede hacerlo.';
    }
    if (r.isConflict) {
      return 'La asistencia cambió en el servidor. Se recargó la tabla. ${r.userMessage}';
    }
    if (r.isUnprocessable) {
      return 'Estado no permitido: ${r.userMessage}';
    }
    return r.userMessage;
  }

  Future<void> _guardar(
    _TablaData d,
    Map<String, dynamic> alumno,
    String fecha,
    String estado, {
    bool? primeraPasada,
    bool? segundaPasada,
  }) async {
    final uid = alumno['id']?.toString() ?? '';
    final r = await _apiService.updateAsistenciaResult(
      widget.claseId,
      uid,
      fecha,
      estado,
      primeraPasada:
          primeraPasada ?? (estado == 'presente' || estado == 'retardo'),
      segundaPasada: segundaPasada ?? (estado == 'presente'),
      reservacionId: widget.reservacionId,
    );
    if (!mounted) return;

    if (r.isSuccess || r.isPending) {
      setState(() {
        d.asistencias.putIfAbsent(uid, () => {})[fecha] = estado;
        if (r.isPending) {
          _pendientes.add('$uid|$fecha');
        } else {
          _pendientes.remove('$uid|$fecha');
        }
      });
      _aviso(
        r.isPending
            ? 'Pendiente de envío: se sincronizará al recuperar conexión.'
            : 'Asistencia actualizada correctamente.',
      );
    } else {
      _aviso(_mensajeEdicion(r), error: true);
      if (r.isConflict) _cargarTabla();
    }
  }

  /// Edición desde la tabla (expanded): diálogo desplazable con estado y pasadas.
  Future<void> _editarCeldaDialog(
    _TablaData d,
    Map<String, dynamic> alumno,
    String fecha,
    String? estadoActual,
  ) async {
    if (widget.soloLectura) return;
    var seleccionado = (estadoActual ?? 'presente').toLowerCase();
    if (seleccionado == 'ausente') seleccionado = 'falta';
    // 'justificado' solo se aplica por el flujo de justificantes (manual => 422).
    final esJustificado =
        seleccionado == 'justificado' || seleccionado == 'justificada';
    if (esJustificado) {
      seleccionado = '';
    } else if (!['presente', 'falta', 'retardo'].contains(seleccionado)) {
      seleccionado = 'presente';
    }
    var primeraPasada = seleccionado == 'presente' || seleccionado == 'retardo';
    var segundaPasada = seleccionado == 'presente';

    final guardado = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AppDialog(
          title: alumno['nombre']?.toString() ?? 'Alumno',
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Fecha: $fecha'),
              if (esJustificado)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                    'Esta celda está justificada por un justificante. Elige un nuevo estado solo si necesitas corregirla.',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final (valor, etiqueta) in const [
                    ('presente', 'Presente (P)'),
                    ('retardo', 'Retardo (R)'),
                    ('falta', 'Falta (F)'),
                  ])
                    ChoiceChip(
                      label: Text(etiqueta),
                      selected: seleccionado == valor,
                      onSelected: (_) => setDlg(() => seleccionado = valor),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('1ra pasada (Entrada)'),
                value: primeraPasada,
                onChanged: (v) => setDlg(() => primeraPasada = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('2da pasada (Salida)'),
                value: segundaPasada,
                onChanged: (v) => setDlg(() => segundaPasada = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed:
                  seleccionado.isEmpty ? null : () => Navigator.pop(ctx, true),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    if (guardado != true || !mounted) return;
    await _guardar(
      d,
      alumno,
      fecha,
      seleccionado,
      primeraPasada: primeraPasada,
      segundaPasada: segundaPasada,
    );
  }

  /// Tutor: ficha del alumno en solo lectura (estadísticas, inasistencias, kárdex).
  void _verFicha(Map<String, dynamic> alumno) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FichaAlumnoLecturaScreen(
          alumnoId: alumno['id']?.toString() ?? '',
          alumnoNombre: alumno['nombre']?.toString() ?? 'Alumno',
          matricula: alumno['matricula']?.toString(),
          claseId: widget.claseId,
          materiaNombre: widget.nombreMateria,
        ),
      ),
    );
  }

  Future<void> _descargarLista() => mostrarDialogoListaAsistencia(
        context,
        claseId: widget.claseId,
        titulo: '${widget.nombreMateria} · ${widget.grupo}',
      );

  Future<void> _verTemas() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TemasClaseScreen(
          claseId: widget.claseId,
          titulo: '${widget.nombreMateria} · ${widget.grupo}',
          soloLectura: widget.soloLectura,
        ),
      ),
    );
    if (mounted) _cargarTabla();
  }

  // ── Build ───────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final body = AsyncView<_TablaData>(
      result: _result,
      onRetry: _cargarTabla,
      isEmpty: (d) => d.alumnos.isEmpty,
      emptyIcon: Icons.people_outline,
      emptyTitle: 'No hay alumnos registrados en esta clase',
      builder: (context, d) => _contenido(context, d),
    );
    if (widget.embedded) return Material(child: body);
    return SessionWrapper(
      child: Scaffold(
        appBar: AppTopBar(
          title: 'Tabla de asistencias',
          subtitle: '${widget.nombreMateria} · ${widget.grupo}',
          actions: [
            if (!widget.soloLectura)
              AppAction(
                icon: Icons.qr_code_2,
                label: 'Pase QR',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ClaseQrScreen(
                      claseId: widget.claseId,
                      nombreMateria: widget.nombreMateria,
                      grupo: widget.grupo,
                    ),
                  ),
                ),
              ),
            AppAction(
              icon: Icons.menu_book_outlined,
              label: widget.soloLectura ? 'Ver temas' : 'Temas por fecha',
              onPressed: _verTemas,
            ),
            AppAction(
              icon: Icons.download,
              label: 'Lista oficial (Excel)',
              onPressed: _descargarLista,
            ),
            AppAction(
              icon: Icons.refresh,
              label: 'Actualizar',
              onPressed: _cargarTabla,
            ),
          ],
        ),
        body: body,
      ),
    );
  }

  Widget _contenido(BuildContext context, _TablaData d) {
    return Column(
      children: [
        _leyenda(context),
        Expanded(
          child: LayoutBuilder(builder: (context, c) {
            if (c.maxWidth >= 840) return _tabla(context, d);
            return _porFecha(context, d, dosColumnas: c.maxWidth >= 600);
          }),
        ),
      ],
    );
  }

  Widget _leyenda(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    final scheme = Theme.of(context).colorScheme;
    Widget item(String code, String label) => Row(
          children: [
            _Insignia(code: code, color: _acento(code, sem, scheme), size: 28),
            const SizedBox(width: AppSpacing.xxs),
            Expanded(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: t.bodySmall?.copyWith(color: scheme.onSurface),
              ),
            ),
          ],
        );
    // Ítems de ancho entero (posiciones sin fracciones) en 2 o 4 columnas.
    return Container(
      width: double.infinity,
      color: scheme.surfaceContainerLow,
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      child: LayoutBuilder(builder: (context, c) {
        final cols = c.maxWidth >= 520 ? 4 : 2;
        final w =
            ((c.maxWidth - AppSpacing.xs * (cols - 1)) / cols).floorToDouble();
        Widget cell(String code, String label) =>
            SizedBox(width: w, child: item(code, label));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              children: [
                cell('P', 'Presente'),
                cell('R', 'Retardo'),
                cell('J', 'Justificado'),
                cell('F', 'Falta'),
              ],
            ),
            Text(
              widget.soloLectura
                  ? 'Solo consulta'
                  : 'Elige una fecha para capturar su tema; edita con P/R/F',
              style: t.bodySmall?.copyWith(color: scheme.onSurface),
            ),
          ],
        );
      }),
    );
  }

  // ── compact / medium: vista por fecha ───────────────────────────────────
  Widget _porFecha(BuildContext context, _TablaData d,
      {required bool dosColumnas}) {
    if (d.fechas.isEmpty) {
      return const StateMessageView(
        icon: Icons.event_busy_outlined,
        title: 'Aún no hay sesiones registradas',
      );
    }
    final t = Theme.of(context).textTheme;
    final fecha = d.fechas[_fechaIdx];
    final tema = d.temas[_soloFecha(fecha)];
    final filas = [for (final al in d.alumnos) _fila(context, d, al, fecha)];
    return RefreshIndicator(
      semanticsLabel: 'Actualizar',
      onRefresh: _cargarTabla,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _selectorFechas(context, d)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md, vertical: AppSpacing.xs),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      tema != null
                          ? 'Unidad ${tema.unidad}: ${tema.tema}'
                          : (widget.soloLectura
                              ? 'Sin tema capturado'
                              : 'Sin tema capturado para esta fecha'),
                      style: t.bodyMedium,
                    ),
                  ),
                  if (!widget.soloLectura)
                    TextButton.icon(
                      onPressed: () => _editarTema(d, fecha),
                      icon: const Icon(Icons.menu_book_outlined),
                      label:
                          Text(tema == null ? 'Capturar tema' : 'Editar tema'),
                    ),
                ],
              ),
            ),
          ),
          if (dosColumnas)
            SliverPadding(
              padding: const EdgeInsets.all(AppSpacing.md),
              sliver: SliverLayoutBuilder(builder: (context, c) {
                final w = (c.crossAxisExtent - AppSpacing.sm) / 2;
                return SliverToBoxAdapter(
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final f in filas) SizedBox(width: w, child: f)
                    ],
                  ),
                );
              }),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.all(AppSpacing.md),
              sliver: SliverList.separated(
                itemCount: filas.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (_, i) => filas[i],
              ),
            ),
        ],
      ),
    );
  }

  Widget _selectorFechas(BuildContext context, _TablaData d) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final escala = MediaQuery.textScalerOf(context);
    final alto = (escala.scale(14) * 1.5 + escala.scale(11) * 1.5 + 28)
        .clamp(76.0, 140.0);
    return SizedBox(
      height: alto,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: AppSpacing.xs),
        itemCount: d.fechas.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, i) {
          final f = d.fechas[i];
          final dt = DateTime.tryParse(f)?.toLocal();
          final tema = d.temas[_soloFecha(f)];
          final sel = i == _fechaIdx;
          final etiqueta = dt == null ? f : fechaCorta(dt).substring(0, 5);
          return Semantics(
            button: true,
            selected: sel,
            label:
                'Fecha $etiqueta${tema != null ? ', unidad ${tema.unidad}' : ''}',
            excludeSemantics: true,
            onTap: () => _tocarFecha(d, i),
            child: Material(
              color: sel ? scheme.primary : scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: () => _tocarFecha(d, i),
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(minWidth: 64, minHeight: 56),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(etiqueta,
                            maxLines: 1,
                            style: t.labelLarge?.copyWith(
                                color:
                                    sel ? scheme.onPrimary : scheme.primary)),
                        Text(
                          tema != null
                              ? 'U${tema.unidad}'
                              : (widget.soloLectura ? '' : '+ tema'),
                          maxLines: 1,
                          style: t.labelSmall?.copyWith(
                              color: sel
                                  ? scheme.onPrimary
                                  : scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Tocar una fecha la selecciona; tocar la ya seleccionada abre su tema
  /// (solo profesor).
  void _tocarFecha(_TablaData d, int i) {
    if (i == _fechaIdx) {
      _editarTema(d, d.fechas[i]);
    } else {
      setState(() => _fechaIdx = i);
    }
  }

  Widget _fila(
    BuildContext context,
    _TablaData d,
    Map<String, dynamic> alumno,
    String fecha,
  ) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final uid = alumno['id']?.toString() ?? '';
    final raw = d.asistencias[uid]?[fecha];
    final code = _codigo(raw);
    final pct = _porcentaje(d, uid);
    final pendiente = _pendientes.contains('$uid|$fecha');
    final nombre = alumno['nombre']?.toString() ?? '';

    final Widget control;
    if (widget.soloLectura) {
      final e = _estado(raw);
      control = e == null
          ? Text('Sin registro', style: t.bodyMedium)
          : StatusChip.asistenciaOf(context, e);
    } else {
      control = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SegmentedButton<String>(
            emptySelectionAllowed: true,
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              minimumSize: const Size(48, 48),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            segments: const [
              ButtonSegment(
                  value: 'presente', label: Text('P'), tooltip: 'Presente'),
              ButtonSegment(
                  value: 'retardo', label: Text('R'), tooltip: 'Retardo'),
              ButtonSegment(value: 'falta', label: Text('F'), tooltip: 'Falta'),
            ],
            selected: {
              if (code == 'P') 'presente',
              if (code == 'R') 'retardo',
              if (code == 'F') 'falta',
            },
            onSelectionChanged: (s) {
              if (s.isEmpty) return;
              _guardar(d, alumno, fecha, s.first);
            },
          ),
          if (code == 'J')
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: StatusChip.asistenciaOf(
                  context, AsistenciaEstado.justificado),
            ),
        ],
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(nombre, style: t.titleMedium?.copyWith(color: scheme.primary)),
            Text('Asistencia acumulada: ${pct.toStringAsFixed(0)}%',
                style: t.bodySmall),
            if (pendiente)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xxs),
                child: Row(
                  children: [
                    const Icon(Icons.cloud_upload_outlined, size: 16),
                    const SizedBox(width: AppSpacing.xxs),
                    Text('Pendiente de envío', style: t.bodySmall),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.xs),
            control,
            if (widget.soloLectura)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _verFicha(alumno),
                  icon: const Icon(Icons.person_search_outlined),
                  label: const Text('Ver ficha'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ── expanded: tabla con columna Alumno anclada ──────────────────────────
  Widget _tabla(BuildContext context, _TablaData d) {
    final t = Theme.of(context).textTheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    final scheme = Theme.of(context).colorScheme;
    final nFechas = d.fechas.length;

    Widget celda(Map<String, dynamic> al, String f) {
      final uid = al['id']?.toString() ?? '';
      final raw = d.asistencias[uid]?[f];
      final code = _codigo(raw);
      return Semantics(
        label:
            '${al['nombre']}, $f: ${_estado(raw)?.name ?? 'sin registro'}${widget.soloLectura ? '' : '. Toca para editar'}',
        excludeSemantics: true,
        child: _Insignia(
          code: code,
          color: _acento(code, sem, scheme),
          pendiente: _pendientes.contains('$uid|$f'),
        ),
      );
    }

    final columnas = <ResponsiveColumn<Map<String, dynamic>>>[
      ResponsiveColumn(
        label: 'Alumno',
        width: 200,
        cell: (c, al) {
          final nombre = Text(
            al['nombre']?.toString() ?? '',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.titleSmall,
          );
          if (!widget.soloLectura) return nombre;
          // Tutor: el nombre abre la ficha del alumno (solo lectura).
          return Semantics(
            button: true,
            label: 'Ver ficha de ${al['nombre']}',
            excludeSemantics: true,
            child: InkWell(
              onTap: () => _verFicha(al),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                child: Align(alignment: Alignment.centerLeft, child: nombre),
              ),
            ),
          );
        },
      ),
      for (final f in d.fechas)
        ResponsiveColumn(
          label: f,
          width: 80,
          headerBuilder: (c) {
            final dt = DateTime.tryParse(f)?.toLocal();
            final tema = d.temas[_soloFecha(f)];
            final contenido = FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(dt == null ? f : fechaCorta(dt).substring(0, 5),
                        style: t.labelLarge),
                    Text(
                      tema != null
                          ? 'U${tema.unidad}'
                          : (widget.soloLectura ? '' : '+ tema'),
                      style: t.labelSmall,
                    ),
                  ],
                ));
            if (widget.soloLectura) return contenido;
            return InkWell(
              onTap: () => _editarTema(d, f),
              child: Semantics(
                button: true,
                label: 'Tema del ${dt == null ? f : fechaCorta(dt)}',
                excludeSemantics: true,
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  child: Center(child: contenido),
                ),
              ),
            );
          },
          cell: (c, al) => Center(child: celda(al, f)),
        ),
      ResponsiveColumn(
        label: '%',
        width: 72,
        cell: (c, al) {
          final pct = _porcentaje(d, al['id']?.toString() ?? '');
          return Text('${pct.toStringAsFixed(0)}%', style: t.titleSmall);
        },
      ),
    ];

    return ResponsiveTable<Map<String, dynamic>>(
      columns: columnas,
      rows: d.alumnos,
      readOnly: widget.soloLectura,
      firstColumnWidth: 200,
      onCellTap: widget.soloLectura
          ? null
          : (al, c) {
              if (c >= 1 && c <= nFechas) {
                final f = d.fechas[c - 1];
                _editarCeldaDialog(
                    d, al, f, d.asistencias[al['id']?.toString() ?? '']?[f]);
              }
            },
    );
  }
}

/// Insignia de estado de una celda: letra (P/R/J/F) con borde del color del
/// estado (nunca solo color).
class _Insignia extends StatelessWidget {
  const _Insignia({
    required this.code,
    required this.color,
    this.size = 32,
    this.pendiente = false,
  });

  final String code;
  final Color color;
  final double size;
  final bool pendiente;

  @override
  Widget build(BuildContext context) {
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: pendiente ? sem.pendiente : color,
          width: pendiente ? 3 : 1.5,
        ),
      ),
      child: Text(
        code,
        style: Theme.of(context)
            .textTheme
            .labelLarge
            ?.copyWith(color: sem.onStatusText),
      ),
    );
  }
}
