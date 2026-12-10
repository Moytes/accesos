import 'dart:io';
import 'package:flutter/material.dart';
import '../theme/app_font_sizes.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/lista_asistencia_archivo.dart';
import '../models/tema_clase.dart';
import '../service/api_result.dart';
import '../service/api_service.dart';
import '../theme/app_colors.dart';

/// Guarda el xlsx descargado en el directorio temporal y devuelve la ruta.
Future<String> guardarListaAsistencia(ListaAsistenciaArchivo archivo) async {
  final dir = await getTemporaryDirectory();
  final path = '${dir.path}/${archivo.fileName}';
  await File(path).writeAsBytes(archivo.bytes, flush: true);
  return path;
}

/// DEV-14: diálogo para descargar la lista oficial de asistencia (plantilla UTEQ EA-F-11)
/// desde `GET /reportes/lista-asistencia`, guardarla y compartirla con share_plus.
///
/// - Unidad: "Todas" o 1..n según los temas capturados de la clase.
/// - Rango de fechas opcional.
/// - Funciona para profesor de la clase y tutor del grupo (solo lectura).
Future<void> mostrarDialogoListaAsistencia(
  BuildContext context, {
  required String claseId,
  required String titulo,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ListaAsistenciaDialog(claseId: claseId, titulo: titulo),
  );
}

class _ListaAsistenciaDialog extends StatefulWidget {
  final String claseId;
  final String titulo;
  const _ListaAsistenciaDialog({required this.claseId, required this.titulo});

  @override
  State<_ListaAsistenciaDialog> createState() => _ListaAsistenciaDialogState();
}

class _ListaAsistenciaDialogState extends State<_ListaAsistenciaDialog> {
  final ApiService _api = ApiService();
  List<int> _unidades = const [];
  int? _unidad; // null = Todas
  DateTime? _desde;
  DateTime? _hasta;
  bool _cargandoTemas = true;
  bool _descargando = false;
  String? _error;
  String? _avisoTemas;

  @override
  void initState() {
    super.initState();
    _cargarTemas();
  }

  Future<void> _cargarTemas() async {
    final ApiResult<List<TemaClase>> r =
        await _api.getTemasClase(widget.claseId);
    if (!mounted) return;
    setState(() {
      _unidades = TemaClase.unidadesDe(r.data ?? const []);
      _cargandoTemas = false;
      _avisoTemas = r.isFailure
          ? 'No se pudieron cargar las unidades (${r.userMessage}). Puedes descargar "Todas".'
          : (_unidades.isEmpty
              ? 'Aún no hay temas capturados; solo está disponible "Todas".'
              : null);
    });
  }

  String _fmt(DateTime? d) =>
      d == null ? 'Sin límite' : DateFormat('dd/MM/yyyy').format(d);

  Future<void> _elegirFecha({required bool esDesde}) async {
    final now = DateTime.now();
    final inicial = (esDesde ? _desde : _hasta) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: inicial,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (esDesde) {
        _desde = picked;
      } else {
        _hasta = picked;
      }
      _error = null;
    });
  }

  Future<void> _descargar() async {
    if (_desde != null && _hasta != null && _hasta!.isBefore(_desde!)) {
      setState(
          () => _error = 'La fecha final no puede ser anterior a la inicial.');
      return;
    }
    setState(() {
      _descargando = true;
      _error = null;
    });
    final iso = DateFormat('yyyy-MM-dd');
    final r = await _api.descargarListaAsistencia(
      claseId: widget.claseId,
      unidad: _unidad,
      desde: _desde == null ? null : iso.format(_desde!),
      hasta: _hasta == null ? null : iso.format(_hasta!),
    );
    if (!mounted) return;

    if (!r.isSuccess || r.data == null) {
      setState(() {
        _descargando = false;
        _error = r.userMessage;
      });
      return;
    }

    try {
      final path = await guardarListaAsistencia(r.data!);
      if (!mounted) return;
      final nav = Navigator.of(context);
      nav.pop();
      await Share.shareXFiles(
        [XFile(path)],
        text: 'Lista de asistencia - ${widget.titulo}',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _descargando = false;
        _error = 'No se pudo guardar o compartir el archivo: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Lista oficial de asistencia'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.titulo,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: 14),
            if (_cargandoTemas)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: LinearProgressIndicator(),
              )
            else ...[
              DropdownButtonFormField<int?>(
                value: _unidad,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Unidad',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('Todas'),
                  ),
                  ..._unidades.map(
                    (u) => DropdownMenuItem<int?>(
                      value: u,
                      child: Text('Unidad $u'),
                    ),
                  ),
                ],
                onChanged:
                    _descargando ? null : (v) => setState(() => _unidad = v),
              ),
              if (_avisoTemas != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _avisoTemas!,
                    style: TextStyle(
                        fontSize: AppFontSize.labelSmall,
                        color: Colors.grey[700]),
                  ),
                ),
            ],
            const SizedBox(height: 14),
            const Text(
              'Rango de fechas (opcional)',
              style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: AppFontSize.bodyMedium),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed:
                        _descargando ? null : () => _elegirFecha(esDesde: true),
                    child: Text(
                      'Desde: ${_fmt(_desde)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _descargando
                        ? null
                        : () => _elegirFecha(esDesde: false),
                    child: Text(
                      'Hasta: ${_fmt(_hasta)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
            if (_desde != null || _hasta != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _descargando
                      ? null
                      : () => setState(() {
                            _desde = null;
                            _hasta = null;
                          }),
                  child: const Text('Quitar rango'),
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: AppColors.dangerRed,
                    fontSize: AppFontSize.bodyMedium,
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _descargando ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        ElevatedButton.icon(
          onPressed: (_descargando || _cargandoTemas) ? null : _descargar,
          icon: _descargando
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.download),
          label:
              Text(_descargando ? 'Descargando...' : 'Descargar y compartir'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryDark,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}
