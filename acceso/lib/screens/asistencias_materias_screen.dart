import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/tema_clase.dart';
import '../service/api_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_colors.dart';
import '../widgets/common_widgets.dart';
import '../widgets/lista_asistencia_dialog.dart';
import 'qralumnos.dart';
import 'temas_clase_screen.dart';

class AsistenciasMateriasScreen extends StatefulWidget {
  final String claseId;
  final String nombreMateria;
  final String grupo;

  /// Modo solo lectura (Tutor): sin edición de celdas, sin QR ni captura de temas.
  final bool soloLectura;

  /// Reservación de salón vinculada, si la app la conoce (se envía en el PATCH).
  final String? reservacionId;

  const AsistenciasMateriasScreen({
    super.key,
    required this.claseId,
    required this.nombreMateria,
    required this.grupo,
    this.soloLectura = false,
    this.reservacionId,
  });

  @override
  State<AsistenciasMateriasScreen> createState() =>
      _AsistenciasMateriasScreenState();
}

class _AsistenciasMateriasScreenState extends State<AsistenciasMateriasScreen> {
  final ApiService _apiService = ApiService();
  List<Map<String, dynamic>> _alumnos = [];
  List<String> _fechas = [];
  Map<String, Map<String, String>> _asistencias = {};
  Map<String, TemaClase> _temasPorFecha = {};
  final Set<String> _pendientes = {}; // celdas "uid|fecha" en cola offline
  bool _isLoading = true;
  bool _fromCache = false;
  String? _errorCarga;

  @override
  void initState() {
    super.initState();
    _cargarTabla();
  }

  String _soloFecha(String raw) => raw.length >= 10 ? raw.substring(0, 10) : raw;

  Future<void> _cargarTabla() async {
    setState(() {
      _isLoading = true;
      _errorCarga = null;
    });
    final tablaFuture = _apiService.getAsistenciasTablaResult(widget.claseId);
    final temasFuture = _apiService.getTemasClase(widget.claseId);
    final tablaRes = await tablaFuture;
    final temasRes = await temasFuture;
    if (!mounted) return;

    final data = tablaRes.data;
    if (data == null) {
      setState(() {
        _errorCarga = tablaRes.userMessage;
        _isLoading = false;
      });
      return;
    }

    final rawAsist = (data['asistencias'] as Map?) ?? const {};
    final Map<String, Map<String, String>> parsed = {};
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

    setState(() {
      _alumnos = List<Map<String, dynamic>>.from(
        data['alumnos'] as List? ?? const [],
      );
      _fechas = List<String>.from(data['fechas'] as List? ?? const []);
      _asistencias = parsed;
      _temasPorFecha = temas;
      _fromCache = tablaRes.fromCache;
      _isLoading = false;
    });
  }

  Future<void> _editarTema(String fecha) async {
    if (widget.soloLectura) return;
    final iso = _soloFecha(fecha);
    final existente = _temasPorFecha[iso];
    final ultima = _temasPorFecha.isEmpty
        ? 1
        : (_temasPorFecha.values.toList()
              ..sort((x, y) => y.fecha.compareTo(x.fecha)))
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tema guardado.'),
          backgroundColor: AppColors.success,
        ),
      );
      await _cargarTabla();
    }
  }

  String _formatFechaCorta(String raw) {
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw;
    return DateFormat('dd/MM').format(dt.toLocal());
  }

  String _codigoCelda(String? estado) {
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

  Color _colorCelda(String codigo) {
    switch (codigo) {
      case 'P':
        return AppColors.success;
      case 'R':
        return AppColors.warning;
      case 'J':
        return AppColors.accentBlue;
      case 'F':
        return AppColors.dangerRed;
      default:
        return Colors.grey;
    }
  }

  Future<void> _editarCelda(
    Map<String, dynamic> alumno,
    String fecha,
    String? estadoActual,
  ) async {
    if (widget.soloLectura) return; // Tutor: solo lectura
    String seleccionado = (estadoActual ?? 'presente').toLowerCase();
    if (seleccionado == 'ausente') seleccionado = 'falta';
    // 'justificado' solo se aplica por el flujo de justificantes (manual => 422):
    // la celda justificada no preselecciona ningún estado.
    final esJustificado =
        seleccionado == 'justificado' || seleccionado == 'justificada';
    if (esJustificado) {
      seleccionado = '';
    } else if (!['presente', 'falta', 'retardo'].contains(seleccionado)) {
      seleccionado = 'presente';
    }
    bool primeraPasada = seleccionado == 'presente' || seleccionado == 'retardo';
    bool segundaPasada = seleccionado == 'presente';

    final guardado = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text(alumno['nombre']?.toString() ?? 'Alumno'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Fecha: $fecha',
                style: TextStyle(color: Colors.grey[700], fontSize: 13),
              ),
              if (esJustificado)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'Esta celda está justificada por un justificante. Elige un nuevo estado solo si necesitas corregirla.',
                    style: TextStyle(fontSize: 12, color: AppColors.warning),
                  ),
                ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _estadoChip(
                    'presente',
                    'Presente (P)',
                    AppColors.success,
                    seleccionado,
                    (v) => setDlgState(() => seleccionado = v),
                  ),
                  _estadoChip(
                    'retardo',
                    'Retardo (R)',
                    AppColors.warning,
                    seleccionado,
                    (v) => setDlgState(() => seleccionado = v),
                  ),
                  _estadoChip(
                    'falta',
                    'Falta (F)',
                    AppColors.dangerRed,
                    seleccionado,
                    (v) => setDlgState(() => seleccionado = v),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('1ra pasada (Entrada)', style: TextStyle(fontSize: 13.5)),
                value: primeraPasada,
                onChanged: (v) => setDlgState(() => primeraPasada = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('2da pasada (Salida)', style: TextStyle(fontSize: 13.5)),
                value: segundaPasada,
                onChanged: (v) => setDlgState(() => segundaPasada = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed:
                  seleccionado.isEmpty ? null : () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                foregroundColor: Colors.white,
              ),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    if (guardado != true || !mounted) return;
    final uid = alumno['id']?.toString() ?? '';

    final r = await _apiService.updateAsistenciaResult(
      widget.claseId,
      uid,
      fecha,
      seleccionado,
      primeraPasada: primeraPasada,
      segundaPasada: segundaPasada,
      reservacionId: widget.reservacionId,
    );
    if (!mounted) return;

    if (r.isSuccess || r.isPending) {
      setState(() {
        _asistencias.putIfAbsent(uid, () => {})[fecha] = seleccionado;
        if (r.isPending) {
          _pendientes.add('$uid|$fecha');
        } else {
          _pendientes.remove('$uid|$fecha');
        }
      });
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          r.isPending
              ? 'Pendiente de envío: se sincronizará al recuperar conexión.'
              : (r.isSuccess
                  ? 'Asistencia actualizada correctamente.'
                  : r.userMessage),
        ),
        backgroundColor: r.isPending
            ? AppColors.warning
            : (r.isSuccess ? AppColors.success : AppColors.dangerRed),
      ),
    );
  }

  Widget _estadoChip(
    String value,
    String label,
    Color color,
    String current,
    ValueChanged<String> onSelected,
  ) {
    final active = current == value;
    return ChoiceChip(
      label: Text(label),
      selected: active,
      selectedColor: color,
      labelStyle: TextStyle(
        color: active ? Colors.white : AppColors.primaryDark,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
      onSelected: (_) => onSelected(value),
    );
  }

  Future<void> _descargarLista() => mostrarDialogoListaAsistencia(
        context,
        claseId: widget.claseId,
        titulo: '${widget.nombreMateria} · ${widget.grupo}',
      );

  @override
  Widget build(BuildContext context) {
    return SessionWrapper(
      child: Scaffold(
        backgroundColor: AppColors.surfaceLight,
        appBar: AppBar(
          backgroundColor: AppColors.primaryDark,
          foregroundColor: Colors.white,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Tabla de Asistencias', style: TextStyle(fontSize: 16.5)),
              Text(
                '${widget.nombreMateria} · ${widget.grupo}',
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
            ],
          ),
          actions: [
            if (!widget.soloLectura)
              IconButton(
                tooltip: 'Pase QR',
                icon: const Icon(Icons.qr_code_2),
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
            IconButton(
              tooltip: widget.soloLectura ? 'Ver temas' : 'Temas por fecha',
              icon: const Icon(Icons.menu_book_outlined),
              onPressed: () async {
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
              },
            ),
            IconButton(
              tooltip: 'Lista oficial (Excel)',
              icon: const Icon(Icons.download),
              onPressed: _descargarLista,
            ),
            IconButton(
              tooltip: 'Actualizar',
              icon: const Icon(Icons.refresh),
              onPressed: _cargarTabla,
            ),
          ],
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _errorCarga != null
                ? StateMessageView(
                    icon: Icons.error_outline,
                    title: 'No se pudo cargar la tabla de asistencias',
                    message: _errorCarga,
                    isError: true,
                    onRetry: _cargarTabla,
                  )
                : _alumnos.isEmpty
                ? StateMessageView(
                    icon: Icons.people_outline,
                    title: 'No hay alumnos registrados en esta clase',
                    onRetry: _cargarTabla,
                  )
                : Column(
                    children: [
                      if (_fromCache) const CacheNoticeBar(),
                      Container(
                        width: double.infinity,
                        color: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            _legend('P', 'Presente', AppColors.success),
                            _legend('R', 'Retardo', AppColors.warning),
                            _legend('J', 'Justificado', AppColors.accentBlue),
                            _legend('F', 'Falta', AppColors.dangerRed),
                            Text(
                              widget.soloLectura
                                  ? '· Solo lectura (tutor)'
                                  : '· Toca una celda para editar · Toca una fecha para capturar su tema',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(12),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: DataTable(
                              headingRowColor: WidgetStateProperty.all(
                                AppColors.primaryDark,
                              ),
                              dataRowColor: WidgetStateProperty.all(Colors.white),
                              border: TableBorder.all(
                                color: Colors.grey.shade300,
                              ),
                              columns: [
                                const DataColumn(
                                  label: Text(
                                    'Alumno',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                ..._fechas.map(
                                  (f) => DataColumn(
                                    label: InkWell(
                                      onTap: widget.soloLectura
                                          ? null
                                          : () => _editarTema(f),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            _formatFechaCorta(f),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          Text(
                                            _temasPorFecha[_soloFecha(f)] != null
                                                ? 'U${_temasPorFecha[_soloFecha(f)]!.unidad}'
                                                : (widget.soloLectura ? '' : '+ tema'),
                                            style: const TextStyle(
                                              color: Colors.white70,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const DataColumn(
                                  label: Text(
                                    '%',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                              rows: _alumnos.map((al) {
                                final uid = al['id']?.toString() ?? '';
                                final mapa = _asistencias[uid] ?? const {};
                                int reg = 0;
                                double score = 0;
                                for (final f in _fechas) {
                                  final c = _codigoCelda(mapa[f]);
                                  if (c != '-') {
                                    reg++;
                                    if (c == 'P' || c == 'J') score += 1;
                                    if (c == 'R') score += 0.5;
                                  }
                                }
                                final pct =
                                    reg > 0 ? (score / reg) * 100.0 : 100.0;

                                return DataRow(
                                  cells: [
                                    DataCell(
                                      SizedBox(
                                        width: 170,
                                        child: Text(
                                          al['nombre']?.toString() ?? '',
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                    ..._fechas.map((f) {
                                      final rawEst = mapa[f];
                                      final code = _codigoCelda(rawEst);
                                      final color = _colorCelda(code);
                                      return DataCell(
                                        Center(
                                          child: Container(
                                            width: 30,
                                            height: 30,
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: color.withOpacity(0.14),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: _pendientes
                                                      .contains('$uid|$f')
                                                  ? Border.all(
                                                      color: AppColors.warning,
                                                      width: 2,
                                                    )
                                                  : null,
                                            ),
                                            child: Text(
                                              code,
                                              style: TextStyle(
                                                color: color,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                        onTap: widget.soloLectura
                                            ? null
                                            : () => _editarCelda(al, f, rawEst),
                                      );
                                    }),
                                    DataCell(
                                      Text(
                                        '${pct.toStringAsFixed(0)}%',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: pct >= 80
                                              ? AppColors.successDark
                                              : AppColors.dangerRed,
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _legend(String code, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 9,
          backgroundColor: color.withOpacity(0.16),
          child: Text(
            code,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11.5)),
      ],
    );
  }
}
