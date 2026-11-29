import 'package:flutter/material.dart';
import '../service/api_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_colors.dart';
import '../widgets/admin_ui_components.dart';

class HorarioSemanalScreen extends StatefulWidget {
  final String? initialGrupoId;
  final String? initialProfesorId;
  final bool readOnly;

  const HorarioSemanalScreen({
    super.key,
    this.initialGrupoId,
    this.initialProfesorId,
    this.readOnly = false,
  });

  @override
  State<HorarioSemanalScreen> createState() => _HorarioSemanalScreenState();
}

class _HorarioSemanalScreenState extends State<HorarioSemanalScreen> {
  final ApiService _api = ApiService();

  static const Map<int, String> _diasNombre = {
    1: 'Lunes',
    2: 'Martes',
    3: 'Miércoles',
    4: 'Jueves',
    5: 'Viernes',
    6: 'Sábado',
    7: 'Domingo',
  };

  static const Map<int, String> _diasCorto = {
    1: 'Lun',
    2: 'Mar',
    3: 'Mié',
    4: 'Jue',
    5: 'Vie',
    6: 'Sáb',
    7: 'Dom',
  };

  static const List<Color> _palette = [
    Color(0xFF004C8C),
    Color(0xFF1B7A3E),
    Color(0xFF6A1B9A),
    Color(0xFFD84315),
    Color(0xFF00695C),
    Color(0xFF283593),
    Color(0xFFAD1457),
  ];

  bool _isLoading = true;
  String _modoFiltro = 'grupo'; // grupo | profesor | salon
  String? _filtroId;
  int _diaSeleccionado = 0; // 0 = Toda la semana, 1..7 = día específico

  List<Map<String, dynamic>> _grupos = [];
  List<Map<String, dynamic>> _profesores = [];
  List<Map<String, dynamic>> _salones = [];
  List<Map<String, dynamic>> _bloques = [];

  @override
  void initState() {
    super.initState();
    if (widget.initialProfesorId != null) {
      _modoFiltro = 'profesor';
      _filtroId = widget.initialProfesorId;
    } else if (widget.initialGrupoId != null) {
      _modoFiltro = 'grupo';
      _filtroId = widget.initialGrupoId;
    }
    _cargarCatalogosYHorario();
  }

  Future<void> _cargarCatalogosYHorario() async {
    setState(() => _isLoading = true);
    final res = await Future.wait([
      _api.getGruposCatalogo(),
      _api.getAllUsers(),
      _api.getSalonesConEstado(),
    ]);

    final grupos = res[0];
    final users = res[1];
    final salones = res[2];
    final profes = users.where((u) {
      final rol = (u['rol'] ?? '').toString().toLowerCase();
      final roles = u['roles'] is List
          ? (u['roles'] as List).map((e) => e.toString().toLowerCase()).toList()
          : <String>[];
      return rol == 'profesor' ||
          rol == 'tutor' ||
          roles.contains('profesor') ||
          roles.contains('tutor');
    }).toList();

    if (_filtroId == null) {
      if (_modoFiltro == 'grupo' && grupos.isNotEmpty) {
        _filtroId = grupos.first['id']?.toString();
      } else if (_modoFiltro == 'profesor' && profes.isNotEmpty) {
        _filtroId = profes.first['id']?.toString();
      } else if (_modoFiltro == 'salon' && salones.isNotEmpty) {
        _filtroId = salones.first['id']?.toString();
      }
    }

    if (!mounted) return;
    setState(() {
      _grupos = grupos;
      _profesores = profes;
      _salones = salones;
    });

    await _cargarHorario();
  }

  Future<void> _cargarHorario() async {
    setState(() => _isLoading = true);
    final list = await _api.getHorarioSemanal(
      grupoId: _modoFiltro == 'grupo' ? _filtroId : null,
      profesorId: _modoFiltro == 'profesor' ? _filtroId : null,
      salonId: _modoFiltro == 'salon' ? _filtroId : null,
    );
    if (!mounted) return;
    setState(() {
      _bloques = list;
      _isLoading = false;
    });
  }

  Color _colorMateria(String key) {
    final hash = key.codeUnits.fold<int>(0, (acc, c) => (acc * 31 + c) & 0x7fffffff);
    return _palette[hash % _palette.length];
  }

  String _fmtTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _eliminarBloque(Map<String, dynamic> b) async {
    final id = (b['horario_id'] ?? b['id'] ?? '').toString();
    if (id.isEmpty) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar bloque de horario'),
        content: Text(
          '¿Eliminar "${b['materia_nombre'] ?? 'Clase'}" del ${_diasNombre[b['dia_semana']] ?? ''} '
          '(${b['hora_inicio']}-${b['hora_fin']})?',
        ),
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

    final ok = await _api.eliminarHorarioClase(id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Bloque eliminado.'
              : (_api.lastError ?? 'No se pudo eliminar.'),
        ),
        backgroundColor: ok ? AppColors.success : AppColors.dangerRed,
      ),
    );
    if (ok) await _cargarHorario();
  }

  Future<void> _asignarBloqueDialog() async {
    if (_grupos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Primero crea al menos un grupo y sus clases.'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    String grupoId = (_modoFiltro == 'grupo' && _filtroId != null)
        ? _filtroId!
        : _grupos.first['id'].toString();
    List<Map<String, dynamic>> clasesGrupo = [];
    String? claseId;
    bool cargandoClases = true;
    bool cargaIniciada = false;

    final Set<int> diasSel = {_diaSeleccionado > 0 ? _diaSeleccionado : 1};
    TimeOfDay horaInicio = const TimeOfDay(hour: 7, minute: 0);
    TimeOfDay horaFin = const TimeOfDay(hour: 9, minute: 0);
    String? salonId = _salones.isNotEmpty ? _salones.first['id']?.toString() : null;

    Future<void> cargarClases(String gId, StateSetter setDlg) async {
      setDlg(() => cargandoClases = true);
      final list = await _api.getClasesCatalogo(grupoId: gId);
      if (!mounted) return;
      setDlg(() {
        clasesGrupo = list;
        claseId = list.isNotEmpty
            ? (list.first['clase_id'] ?? list.first['id'])?.toString()
            : null;
        cargandoClases = false;
      });
    }

    bool horarioValido() {
      final iniMin = horaInicio.hour * 60 + horaInicio.minute;
      final finMin = horaFin.hour * 60 + horaFin.minute;
      return iniMin >= 7 * 60 &&
          iniMin <= 22 * 60 &&
          finMin <= 23 * 60 &&
          finMin > iniMin;
    }

    final save = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          if (!cargaIniciada) {
            cargaIniciada = true;
            Future.microtask(() => cargarClases(grupoId, setDlg));
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Asignar Bloque de Horario (7 AM - 10 PM)',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: grupoId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Grupo',
                      border: OutlineInputBorder(),
                    ),
                    items: _grupos.map((g) {
                      final cod = (g['codigo'] ?? '').toString();
                      final car = (g['carrera'] ?? '').toString();
                      return DropdownMenuItem(
                        value: g['id'].toString(),
                        child: Text(
                          car.isNotEmpty ? '$cod · $car' : cod,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: (v) {
                      if (v != null) {
                        grupoId = v;
                        cargarClases(v, setDlg);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  if (cargandoClases)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (clasesGrupo.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF8E1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.warning),
                      ),
                      child: const Text(
                        'Este grupo aún no tiene clases asignadas. Créalas primero en "Crear Clase".',
                        style: TextStyle(fontSize: 12.5),
                      ),
                    )
                  else
                    DropdownButtonFormField<String>(
                      value: claseId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Clase (Materia · Profesor)',
                        border: OutlineInputBorder(),
                      ),
                      items: clasesGrupo.map((c) {
                        final cid = (c['clase_id'] ?? c['id'] ?? '').toString();
                        final mat = (c['materia_nombre'] ?? 'Materia').toString();
                        final prof = (c['profesor_nombre'] ?? '').toString();
                        return DropdownMenuItem(
                          value: cid,
                          child: Text(
                            prof.isNotEmpty ? '$mat · $prof' : mat,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (v) => setDlg(() => claseId = v),
                    ),
                  const SizedBox(height: 12),
                  const Text(
                    'Días de la semana (puedes marcar varios):',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: _diasCorto.entries.map((e) {
                      final sel = diasSel.contains(e.key);
                      return FilterChip(
                        label: Text(e.value),
                        selected: sel,
                        selectedColor: AppColors.primaryDark,
                        checkmarkColor: Colors.white,
                        labelStyle: TextStyle(
                          color: sel ? Colors.white : AppColors.primaryDark,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                        onSelected: (v) {
                          setDlg(() {
                            if (v) {
                              diasSel.add(e.key);
                            } else if (diasSel.length > 1) {
                              diasSel.remove(e.key);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Franjas rápidas:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final slot in const [
                        (7, 9),
                        (9, 11),
                        (11, 13),
                        (14, 16),
                        (16, 18),
                        (18, 20),
                        (20, 22),
                        (22, 23),
                      ])
                        ActionChip(
                          label: Text(
                            '${slot.$1.toString().padLeft(2, '0')}:00-${slot.$2.toString().padLeft(2, '0')}:00',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          onPressed: () => setDlg(() {
                            horaInicio = TimeOfDay(hour: slot.$1, minute: 0);
                            horaFin = TimeOfDay(hour: slot.$2, minute: 0);
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showTimePicker(
                              context: ctx,
                              initialTime: horaInicio,
                            );
                            if (picked != null) setDlg(() => horaInicio = picked);
                          },
                          icon: const Icon(Icons.access_time, size: 17),
                          label: Text('Inicio: ${_fmtTime(horaInicio)}'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showTimePicker(
                              context: ctx,
                              initialTime: horaFin,
                            );
                            if (picked != null) setDlg(() => horaFin = picked);
                          },
                          icon: const Icon(Icons.access_time_filled, size: 17),
                          label: Text('Fin: ${_fmtTime(horaFin)}'),
                        ),
                      ),
                    ],
                  ),
                  if (!horarioValido())
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text(
                        'Horario válido: 07:00 a 22:00 inicio (fin máximo 23:00 y > inicio).',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.dangerRed,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (_salones.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: salonId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Salón asignado',
                        border: OutlineInputBorder(),
                      ),
                      items: _salones.map((s) {
                        final num = (s['numero'] ?? '').toString();
                        final nom = (s['nombre'] ?? '').toString();
                        final edif = (s['edificio'] ?? '').toString();
                        return DropdownMenuItem(
                          value: s['id'].toString(),
                          child: Text(
                            '$num${nom.isNotEmpty ? " · $nom" : ""}${edif.isNotEmpty ? " ($edif)" : ""}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (v) => setDlg(() => salonId = v),
                    ),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: (claseId != null && horarioValido())
                          ? () => Navigator.pop(ctx, true)
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryDark,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text(
                        'Guardar en ${diasSel.length} ${diasSel.length == 1 ? "día" : "días"}',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (save == true && claseId != null) {
      final diasOrdenados = diasSel.toList()..sort();
      final res = await _api.crearHorarioClase(
        claseId: claseId!,
        salonId: salonId,
        diaSemana: diasOrdenados.first,
        diasSemana: diasOrdenados,
        horaInicio: _fmtTime(horaInicio),
        horaFin: _fmtTime(horaFin),
      );
      if (!mounted) return;
      if (res != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Horario guardado (${diasOrdenados.length} ${diasOrdenados.length == 1 ? "día" : "días"}).',
            ),
            backgroundColor: AppColors.success,
          ),
        );
        if (_modoFiltro == 'grupo') _filtroId = grupoId;
        await _cargarHorario();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_api.lastError ?? 'No se pudo asignar el horario.'),
            backgroundColor: AppColors.dangerRed,
          ),
        );
      }
    }
  }

  List<Map<String, dynamic>> _itemsFiltroActual() {
    switch (_modoFiltro) {
      case 'profesor':
        return _profesores;
      case 'salon':
        return _salones;
      case 'grupo':
      default:
        return _grupos;
    }
  }

  String _labelItemFiltro(Map<String, dynamic> item) {
    if (_modoFiltro == 'grupo') {
      final cod = (item['codigo'] ?? '').toString();
      final car = (item['carrera'] ?? '').toString();
      return car.isNotEmpty ? '$cod · $car' : cod;
    }
    if (_modoFiltro == 'profesor') {
      return (item['nombre'] ?? '').toString();
    }
    final num = (item['numero'] ?? '').toString();
    final nom = (item['nombre'] ?? '').toString();
    return nom.isNotEmpty ? '$num · $nom' : num;
  }

  Widget _buildBloqueCard(Map<String, dynamic> b) {
    final materia = (b['materia_nombre'] ?? 'Materia').toString();
    final grupo = (b['grupo_codigo'] ?? '').toString();
    final profe = (b['profesor_nombre'] ?? '').toString();
    final hi = (b['hora_inicio'] ?? '').toString();
    final hf = (b['hora_fin'] ?? '').toString();
    final salonNum = (b['salon_numero'] ?? '').toString();
    final salonNom = (b['salon_nombre'] ?? '').toString();
    final salonEdif = (b['salon_edificio'] ?? '').toString();
    final salonText = salonNom.isNotEmpty
        ? '$salonNum · $salonNom${salonEdif.isNotEmpty ? " ($salonEdif)" : ""}'
        : (salonNum.isNotEmpty ? salonNum : 'Sin salón asignado');
    final reubicadoHoy = b['reubicado_hoy'] == true;
    final salonHoyNum = (b['salon_hoy_numero'] ?? '').toString();
    final salonHoyNom = (b['salon_hoy_nombre'] ?? '').toString();
    final color = _colorMateria(materia);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Container(
              width: 6,
              decoration: BoxDecoration(
                color: color,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(14),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: color.withAlpha(24),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '$hi - $hf',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: color,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (grupo.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSoftBlue,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              grupo,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ),
                        const Spacer(),
                        if (!widget.readOnly)
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 20,
                              color: AppColors.dangerRed,
                            ),
                            tooltip: 'Eliminar bloque',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () => _eliminarBloque(b),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      materia,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Docente: $profe',
                      style: TextStyle(fontSize: 12.5, color: Colors.grey[700]),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Aula habitual: $salonText',
                      style: TextStyle(fontSize: 12.5, color: Colors.grey[700]),
                    ),
                    if (reubicadoHoy) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.warning.withAlpha(32),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Cambio hoy: $salonHoyNum${salonHoyNom.isNotEmpty ? " · $salonHoyNom" : ""}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFB26A00),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final itemsFiltro = _itemsFiltroActual();
    final diasAMostrar = _diaSeleccionado == 0
        ? [1, 2, 3, 4, 5, 6, 7]
        : [_diaSeleccionado];

    return SessionWrapper(
      child: Scaffold(
        backgroundColor: AppColors.surfaceLight,
        appBar: AppBar(
          backgroundColor: AppColors.primaryDark,
          foregroundColor: Colors.white,
          title: const Text('Horario Semanal (7 AM - 10 PM)'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _cargarHorario,
            ),
          ],
        ),
        floatingActionButton: widget.readOnly
            ? null
            : FloatingActionButton.extended(
                backgroundColor: AppColors.primaryDark,
                foregroundColor: Colors.white,
                onPressed: _asignarBloqueDialog,
                icon: const Icon(Icons.add),
                label: const Text('Asignar Bloque'),
              ),
        body: Column(
          children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Column(
                children: [
                  Row(
                    children: [
                      for (final m in const [
                        ('grupo', 'Por Grupo'),
                        ('profesor', 'Por Profesor'),
                        ('salon', 'Por Salón'),
                      ]) ...[
                        ChoiceChip(
                          label: Text(m.$2),
                          selected: _modoFiltro == m.$1,
                          selectedColor: AppColors.primaryDark,
                          labelStyle: TextStyle(
                            color: _modoFiltro == m.$1
                                ? Colors.white
                                : AppColors.primaryDark,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                          onSelected: (_) {
                            setState(() {
                              _modoFiltro = m.$1;
                              final next = _itemsFiltroActual();
                              _filtroId = next.isNotEmpty
                                  ? next.first['id']?.toString()
                                  : null;
                            });
                            _cargarHorario();
                          },
                        ),
                        const SizedBox(width: 6),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (itemsFiltro.isNotEmpty)
                    DropdownButtonFormField<String>(
                      value: itemsFiltro.any(
                              (e) => e['id']?.toString() == _filtroId)
                          ? _filtroId
                          : itemsFiltro.first['id']?.toString(),
                      isExpanded: true,
                      decoration: const InputDecoration(
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: itemsFiltro
                          .map(
                            (e) => DropdownMenuItem(
                              value: e['id'].toString(),
                              child: Text(
                                _labelItemFiltro(e),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        setState(() => _filtroId = v);
                        _cargarHorario();
                      },
                    ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: Text('Todos (${_bloques.length})'),
                          selected: _diaSeleccionado == 0,
                          selectedColor: AppColors.primaryDark,
                          labelStyle: TextStyle(
                            color: _diaSeleccionado == 0
                                ? Colors.white
                                : AppColors.primaryDark,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (_) =>
                              setState(() => _diaSeleccionado = 0),
                        ),
                        const SizedBox(width: 6),
                        for (final e in _diasCorto.entries) ...[
                          ChoiceChip(
                            label: Text(
                              '${e.value} (${_bloques.where((b) => b['dia_semana'] == e.key).length})',
                            ),
                            selected: _diaSeleccionado == e.key,
                            selectedColor: AppColors.primaryDark,
                            labelStyle: TextStyle(
                              color: _diaSeleccionado == e.key
                                  ? Colors.white
                                  : AppColors.primaryDark,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                            onSelected: (_) =>
                                setState(() => _diaSeleccionado = e.key),
                          ),
                          const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ResponsiveContainer(
                padding: EdgeInsets.zero,
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                        onRefresh: _cargarHorario,
                        child: _bloques.isEmpty
                            ? ListView(
                                padding: const EdgeInsets.all(32),
                                children: [
                                  Icon(
                                    Icons.calendar_view_week_outlined,
                                    size: 62,
                                    color: Colors.grey[400],
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'No hay bloques asignados para este filtro.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: Colors.grey[600]),
                                  ),
                                ],
                              )
                            : ListView(
                                padding: const EdgeInsets.fromLTRB(
                                    14, 14, 14, 90),
                                children: [
                                  for (final d in diasAMostrar) ...[
                                    if (_bloques
                                        .where((b) => b['dia_semana'] == d)
                                        .isNotEmpty) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(
                                            top: 6, bottom: 8),
                                        child: Text(
                                          _diasNombre[d] ?? '',
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.primaryDark,
                                          ),
                                        ),
                                      ),
                                      ..._bloques
                                          .where((b) => b['dia_semana'] == d)
                                          .map(_buildBloqueCard),
                                    ],
                                  ],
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
}
