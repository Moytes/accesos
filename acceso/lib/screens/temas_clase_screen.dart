import 'package:flutter/material.dart';
import '../theme/app_font_sizes.dart';
import 'package:intl/intl.dart';
import '../models/tema_clase.dart';
import '../service/api_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_colors.dart';
import '../widgets/common_widgets.dart';

/// Diálogo para capturar/editar unidad y tema de una fecha de la clase (DEV-15).
/// Devuelve `true` si se guardó. Solo debe ofrecerse al profesor (el tutor no edita).
Future<bool> mostrarDialogoTema(
  BuildContext context, {
  required String claseId,
  DateTime? fecha,
  TemaClase? existente,
  int unidadSugerida = 1,
}) async {
  final api = ApiService();
  DateTime fechaSel = fecha ??
      (existente != null
          ? (DateTime.tryParse(existente.fecha) ?? DateTime.now())
          : DateTime.now());
  int unidad = existente?.unidad ?? unidadSugerida;
  final temaCtrl = TextEditingController(text: existente?.tema ?? '');
  bool guardando = false;
  String? error;
  // Con una fecha concreta (columna de la tabla) no se deja cambiarla para no
  // sobrescribir otro día sin querer; desde "Agregar" sí es editable.
  final fechaFija = existente != null || fecha != null;

  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) => AlertDialog(
        title: Text(existente == null ? 'Tema de la clase' : 'Editar tema'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Fecha: ${DateFormat('dd/MM/yyyy').format(fechaSel)}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (!fechaFija)
                    TextButton(
                      onPressed: guardando
                          ? null
                          : () async {
                              final p = await showDatePicker(
                                context: ctx,
                                initialDate: fechaSel,
                                firstDate: DateTime(DateTime.now().year - 1),
                                lastDate:
                                    DateTime(DateTime.now().year + 1, 12, 31),
                              );
                              if (p != null) setDlg(() => fechaSel = p);
                            },
                      child: const Text('Cambiar'),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                value: unidad,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Unidad',
                  border: OutlineInputBorder(),
                ),
                items: List.generate(
                  20,
                  (i) => DropdownMenuItem(
                      value: i + 1, child: Text('Unidad ${i + 1}')),
                ),
                onChanged: guardando
                    ? null
                    : (v) {
                        if (v != null) setDlg(() => unidad = v);
                      },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: temaCtrl,
                maxLines: 3,
                maxLength: 500,
                enabled: !guardando,
                decoration: const InputDecoration(
                  labelText: 'Tema',
                  border: OutlineInputBorder(),
                ),
              ),
              if (error != null)
                Text(
                  error!,
                  style: const TextStyle(
                      color: AppColors.dangerRed,
                      fontSize: AppFontSize.bodyMedium),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: guardando ? null : () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: guardando
                ? null
                : () async {
                    if (temaCtrl.text.trim().isEmpty) {
                      setDlg(() => error = 'Escribe el tema de la clase.');
                      return;
                    }
                    setDlg(() {
                      guardando = true;
                      error = null;
                    });
                    final r = await api.guardarTemaClase(
                      claseId: claseId,
                      fecha: DateFormat('yyyy-MM-dd').format(fechaSel),
                      unidad: unidad,
                      tema: temaCtrl.text,
                    );
                    if (!ctx.mounted) return;
                    if (r.isSuccess) {
                      Navigator.pop(ctx, true);
                    } else {
                      setDlg(() {
                        guardando = false;
                        error = r.userMessage;
                      });
                    }
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryDark,
              foregroundColor: Colors.white,
            ),
            child: Text(guardando ? 'Guardando...' : 'Guardar'),
          ),
        ],
      ),
    ),
  );
  // El controlador se libera por GC: la ruta del diálogo aún se está animando
  // al cerrar y un dispose() inmediato dispara "used after being disposed".
  return saved == true;
}

/// Lista de temas por fecha de una clase. Profesor: puede agregar, editar y borrar.
/// Tutor ([soloLectura]=true): únicamente consulta.
class TemasClaseScreen extends StatefulWidget {
  /// true: se muestra dentro de un RoleShell (sin AppBar ni SessionWrapper propios).
  final bool embedded;

  final String claseId;
  final String titulo;
  final bool soloLectura;

  const TemasClaseScreen({
    super.key,
    required this.claseId,
    required this.titulo,
    this.soloLectura = false,
    this.embedded = false,
  });

  @override
  State<TemasClaseScreen> createState() => _TemasClaseScreenState();
}

class _TemasClaseScreenState extends State<TemasClaseScreen> {
  final ApiService _api = ApiService();
  List<TemaClase> _temas = [];
  bool _cargando = true;
  bool _fromCache = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    final r = await _api.getTemasClase(widget.claseId);
    if (!mounted) return;
    setState(() {
      _cargando = false;
      if (r.data != null) {
        _temas = [...r.data!]..sort((a, b) => b.fecha.compareTo(a.fecha));
        _fromCache = r.fromCache;
      } else {
        _error = r.userMessage;
      }
    });
  }

  /// _temas ya está ordenado por fecha descendente.
  int get _ultimaUnidad => _temas.isEmpty ? 1 : _temas.first.unidad;

  Future<void> _agregar([TemaClase? existente]) async {
    final ok = await mostrarDialogoTema(
      context,
      claseId: widget.claseId,
      existente: existente,
      unidadSugerida: _ultimaUnidad,
    );
    if (ok && mounted) await _cargar();
  }

  Future<void> _eliminar(TemaClase t) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar tema'),
        content: Text('¿Eliminar el tema del ${t.fecha}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.dangerRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    final r = await _api.eliminarTemaClase(
      claseId: widget.claseId,
      fecha: t.fecha,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(r.isSuccess ? 'Tema eliminado.' : r.userMessage),
        backgroundColor: r.isSuccess ? AppColors.success : AppColors.dangerRed,
      ),
    );
    if (r.isSuccess) await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(
              backgroundColor: AppColors.primaryDark,
              foregroundColor: Colors.white,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Temas por fecha',
                      style: TextStyle(fontSize: AppFontSize.bodyLarge)),
                  Text(
                    widget.titulo,
                    style: const TextStyle(
                        fontSize: AppFontSize.bodySmall, color: Colors.white70),
                  ),
                ],
              ),
            ),
      floatingActionButton: widget.soloLectura
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _agregar(),
              backgroundColor: AppColors.primaryDark,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Agregar tema'),
            ),
      body: Column(
        children: [
          if (_fromCache) const CacheNoticeBar(),
          Expanded(child: _cuerpo()),
        ],
      ),
    );
    return widget.embedded ? scaffold : SessionWrapper(child: scaffold);
  }

  Widget _cuerpo() {
    if (_cargando) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return StateMessageView(
        icon: Icons.error_outline,
        title: 'No se pudieron cargar los temas',
        message: _error,
        isError: true,
        onRetry: _cargar,
      );
    }
    if (_temas.isEmpty) {
      return StateMessageView(
        icon: Icons.menu_book_outlined,
        title: 'Aún no hay temas capturados',
        message: widget.soloLectura
            ? 'El profesor todavía no ha registrado temas para esta clase.'
            : 'Agrega el tema de cada sesión para poder filtrar la lista oficial por unidad.',
        onRetry: _cargar,
      );
    }
    return RefreshIndicator(
      onRefresh: _cargar,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
        itemCount: _temas.length,
        itemBuilder: (ctx, i) {
          final t = _temas[i];
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            color: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.primaryDark,
                child: Text(
                  'U${t.unidad}',
                  style: const TextStyle(
                      color: Colors.white, fontSize: AppFontSize.bodySmall),
                ),
              ),
              title: Text(
                t.tema,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(t.fecha),
              trailing: widget.soloLectura
                  ? null
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Editar',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _agregar(t),
                        ),
                        IconButton(
                          tooltip: 'Eliminar',
                          icon: const Icon(
                            Icons.delete_outline,
                            color: AppColors.dangerRed,
                          ),
                          onPressed: () => _eliminar(t),
                        ),
                      ],
                    ),
            ),
          );
        },
      ),
    );
  }
}
