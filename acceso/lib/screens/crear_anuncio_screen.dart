import 'package:flutter/material.dart';
import '../theme/app_font_sizes.dart';
import '../config/api_config.dart';
import '../service/api_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_colors.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/ui.dart';
import '../widgets/anuncio_helpers.dart';

class CrearAnuncioScreen extends StatefulWidget {
  final String profesorId;
  final String? nombreProfesor;
  final List<Map<String, dynamic>> materias;
  final Map<String, dynamic>? anuncioExistente;
  final String? initialMateriaId;
  final String? initialClaseId;
  final String? initialGrupo;
  final String? initialMateriaNombre;

  const CrearAnuncioScreen({
    super.key,
    required this.profesorId,
    this.nombreProfesor,
    this.materias = const [],
    this.anuncioExistente,
    this.initialMateriaId,
    this.initialClaseId,
    this.initialGrupo,
    this.initialMateriaNombre,
  });

  @override
  State<CrearAnuncioScreen> createState() => _CrearAnuncioScreenState();
}

class _CrearAnuncioScreenState extends State<CrearAnuncioScreen> {
  final ApiService _api = ApiService();
  final _tituloCtrl = TextEditingController();
  final _mensajeCtrl = TextEditingController();

  bool get _isEditMode => widget.anuncioExistente != null;

  String _tipo = 'aviso';
  List<Map<String, dynamic>> _materias = [];
  Map<String, dynamic>? _materiaSeleccionada;
  String? _grupoSeleccionado;
  String? _claseIdSeleccionada;
  bool _todasLasMaterias = true;

  List<Map<String, dynamic>> _grupos = [];
  bool _loadingMaterias = false;
  bool _loadingGrupos = false;
  bool _isPublicando = false;

  @override
  void initState() {
    super.initState();
    _inicializarEstado();
  }

  Future<void> _inicializarEstado() async {
    _materias = widget.materias
        .map((m) => {
              'id': m['id']?.toString() ?? '',
              'nombre':
                  (m['nombre'] ?? m['nom_mat'] ?? 'Sin nombre').toString(),
            })
        .where((m) => (m['id'] as String).isNotEmpty)
        .toList();

    final existente = widget.anuncioExistente;
    if (existente != null) {
      _tituloCtrl.text = (existente['titulo'] ?? '').toString();
      _mensajeCtrl.text = (existente['mensaje'] ?? '').toString();
      _tipo = AnuncioHelper.normalizeTipo(existente['tipo']?.toString());
      _todasLasMaterias = false;
    }

    final initMateriaId =
        (existente?['materia_id'] ?? widget.initialMateriaId)?.toString();
    final initClaseId =
        (existente?['clase_id'] ?? widget.initialClaseId)?.toString();
    final initGrupo = (existente?['grupo'] ?? widget.initialGrupo)?.toString();
    final initMateriaNombre =
        (existente?['materia_nombre'] ?? widget.initialMateriaNombre)
            ?.toString();

    if (initMateriaId != null && initMateriaId.isNotEmpty ||
        initClaseId != null && initClaseId.isNotEmpty) {
      _todasLasMaterias = false;
    }

    if (_materias.isEmpty && _todasLasMaterias == false) {
      setState(() => _loadingMaterias = true);
      final fetched = await _api.getMateriasByProfesor(widget.profesorId);
      if (!mounted) return;
      _materias = fetched
          .map((m) => {
                'id': m['id']?.toString() ?? '',
                'nombre':
                    (m['nom_mat'] ?? m['nombre'] ?? 'Sin nombre').toString(),
              })
          .where((m) => (m['id'] as String).isNotEmpty)
          .toList();
      if (_materias.isEmpty &&
          initMateriaId != null &&
          initMateriaId.isNotEmpty) {
        _materias = [
          {
            'id': initMateriaId,
            'nombre':
                (initMateriaNombre != null && initMateriaNombre.isNotEmpty)
                    ? initMateriaNombre
                    : 'Materia seleccionada',
          }
        ];
      }
      _loadingMaterias = false;
    }

    if (initMateriaId != null && initMateriaId.isNotEmpty) {
      final match = _materias.cast<Map<String, dynamic>?>().firstWhere(
            (m) => m?['id']?.toString() == initMateriaId,
            orElse: () => null,
          );
      final selected = match ??
          {
            'id': initMateriaId,
            'nombre':
                (initMateriaNombre != null && initMateriaNombre.isNotEmpty)
                    ? initMateriaNombre
                    : 'Materia seleccionada',
          };
      if (match == null) {
        _materias = [..._materias, selected];
      }
      await _onMateriaChanged(
        selected,
        preselectGrupo:
            (initGrupo != null && initGrupo.isNotEmpty) ? initGrupo : null,
        preselectClaseId: (initClaseId != null && initClaseId.isNotEmpty)
            ? initClaseId
            : null,
      );
    } else if (initClaseId != null && initClaseId.isNotEmpty) {
      _claseIdSeleccionada = initClaseId;
      _grupoSeleccionado =
          (initGrupo != null && initGrupo.isNotEmpty) ? initGrupo : null;
      if (mounted) setState(() {});
    } else if (mounted) {
      setState(() {});
    }
  }

  Future<void> _onMateriaChanged(
    Map<String, dynamic>? materia, {
    String? preselectGrupo,
    String? preselectClaseId,
  }) async {
    setState(() {
      _materiaSeleccionada = materia;
      _grupoSeleccionado = preselectGrupo;
      _claseIdSeleccionada = preselectClaseId;
      _grupos = [];
    });

    final matId = materia?['id']?.toString() ?? '';
    if (matId.isEmpty) return;

    setState(() => _loadingGrupos = true);
    final rawGrupos = await _api.getGruposByMateria(matId);
    if (!mounted) return;

    final normalizedGrupos = rawGrupos
        .map((g) => {
              'grupo': (g['grupo'] ?? g['nombre'] ?? '').toString(),
              'clase_id': (g['clase_id'] ?? g['id'] ?? '').toString(),
            })
        .where((g) => (g['grupo'] as String).isNotEmpty)
        .toList();

    String? resolvedClase = preselectClaseId;
    if (preselectGrupo != null &&
        preselectGrupo.isNotEmpty &&
        (resolvedClase == null || resolvedClase.isEmpty)) {
      final hit = normalizedGrupos.cast<Map<String, dynamic>?>().firstWhere(
            (g) =>
                g?['grupo']?.toString().toLowerCase() ==
                preselectGrupo.toLowerCase(),
            orElse: () => null,
          );
      resolvedClase = hit?['clase_id']?.toString();
    }

    setState(() {
      _grupos = normalizedGrupos;
      _claseIdSeleccionada = (resolvedClase != null && resolvedClase.isNotEmpty)
          ? resolvedClase
          : null;
      _loadingGrupos = false;
    });
  }

  void _selectGrupo(Map<String, dynamic>? item) {
    setState(() {
      if (item == null) {
        _grupoSeleccionado = null;
        _claseIdSeleccionada = null;
      } else {
        _grupoSeleccionado = item['grupo']?.toString();
        final cid = item['clase_id']?.toString() ?? '';
        _claseIdSeleccionada = cid.isNotEmpty ? cid : null;
      }
    });
  }

  void _showMessage(String text, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: color),
    );
  }

  Future<void> _guardar() async {
    final titulo = _tituloCtrl.text.trim();
    final mensaje = _mensajeCtrl.text.trim();

    if (titulo.isEmpty || mensaje.isEmpty) {
      _showMessage('Por favor completa título y mensaje', AppColors.warning);
      return;
    }

    if (!_todasLasMaterias &&
        _materiaSeleccionada == null &&
        (_claseIdSeleccionada == null || _claseIdSeleccionada!.isEmpty)) {
      _showMessage('Selecciona una materia o clase destino', AppColors.warning);
      return;
    }

    setState(() => _isPublicando = true);

    if (_isEditMode) {
      await _guardarEdicion(titulo, mensaje);
      return;
    }

    bool exito = false;
    String? anuncioId;
    final materiasIds = <String>[];

    if (_todasLasMaterias) {
      for (final materia in _materias) {
        final mid = materia['id']?.toString() ?? '';
        if (mid.isEmpty) continue;
        final result = await _api.crearAnuncio(
          profesorId: widget.profesorId,
          materiaId: mid,
          grupo: null,
          titulo: titulo,
          mensaje: mensaje,
          tipo: _tipo,
        );
        if (result != null) {
          exito = true;
          anuncioId = result['id']?.toString();
          materiasIds.add(mid);
        }
      }
    } else {
      final mid = _materiaSeleccionada?['id']?.toString();
      final result = await _api.crearAnuncio(
        profesorId: widget.profesorId,
        materiaId: (mid != null && mid.isNotEmpty) ? mid : null,
        claseId: _claseIdSeleccionada,
        grupo: _grupoSeleccionado,
        titulo: titulo,
        mensaje: mensaje,
        tipo: _tipo,
      );
      if (result != null) {
        exito = true;
        anuncioId = result['id']?.toString();
        if (mid != null && mid.isNotEmpty) {
          materiasIds.add(mid);
        } else if (_claseIdSeleccionada != null) {
          materiasIds.add(_claseIdSeleccionada!);
        }
      }
    }

    if (exito && mounted) {
      for (final materiaId in materiasIds) {
        await _enviarNotificacionesPush(
          materiaId: materiaId,
          claseId: _todasLasMaterias ? null : _claseIdSeleccionada,
          grupo: _todasLasMaterias ? null : _grupoSeleccionado,
          anuncioId: anuncioId,
        );
      }
    }

    if (!mounted) return;
    setState(() => _isPublicando = false);

    if (exito) {
      _showMessage('Aviso publicado exitosamente', AppColors.successDark);
      Navigator.pop(context, true);
    } else {
      _showMessage(
        _api.lastError ?? 'Error al publicar el aviso',
        AppColors.dangerRed,
      );
    }
  }

  Future<void> _guardarEdicion(String titulo, String mensaje) async {
    final existente = widget.anuncioExistente!;
    final anuncioId = existente['id']?.toString() ?? '';
    final materiaId = _materiaSeleccionada?['id']?.toString() ?? '';
    final claseId = _claseIdSeleccionada ?? '';
    final grupo = _grupoSeleccionado ?? '';

    final updated = await _api.actualizarAnuncio(
      anuncioId: anuncioId,
      titulo: titulo,
      mensaje: mensaje,
      tipo: _tipo,
      materiaId: materiaId,
      claseId: claseId,
      grupo: grupo,
    );

    if (!mounted) return;
    setState(() => _isPublicando = false);

    if (updated != null) {
      _showMessage('Aviso actualizado correctamente', AppColors.successDark);
      Navigator.pop(context, true);
    } else {
      _showMessage(
        _api.lastError ?? 'No se pudo actualizar el aviso',
        AppColors.dangerRed,
      );
    }
  }

  Future<void> _enviarNotificacionesPush({
    required String materiaId,
    String? claseId,
    String? grupo,
    String? anuncioId,
  }) async {
    if (!ApiConfig.enablePushNotifications) return;
    try {
      final nombreProfesor = widget.nombreProfesor ?? 'Profesor';
      final materiaNombre = _todasLasMaterias
          ? (_materias.firstWhere(
                    (m) => m['id'] == materiaId,
                    orElse: () => {'nombre': 'tu materia'},
                  )['nombre'] ??
                  'tu materia')
              .toString()
          : (_materiaSeleccionada?['nombre'] ??
                  widget.initialMateriaNombre ??
                  'tu materia')
              .toString();

      final meta = AnuncioHelper.metaFor(_tipo);
      final tituloNotificacion =
          '${meta.shortLabel}: ${_tituloCtrl.text.trim()}';
      var cuerpoNotificacion =
          '$nombreProfesor publicó un aviso (${meta.label}) en $materiaNombre';
      if (grupo != null && grupo.isNotEmpty) {
        cuerpoNotificacion += ' (Grupo $grupo)';
      }

      await _api.enviarNotificacionPush(
        titulo: tituloNotificacion,
        cuerpo: cuerpoNotificacion,
        // El servidor resuelve los tokens y valida que el destino sea tuyo (clase o grupo).
        claseId: claseId,
        materiaId: materiaId == claseId ? null : materiaId,
        grupo: grupo,
        data: {
          'screen': 'notificaciones',
          'anuncio_id': anuncioId ?? '',
          'tipo': _tipo,
        },
      );
    } catch (e) {
      debugPrint('Error enviando push de anuncio: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLockedContext = !_isEditMode &&
        ((widget.initialMateriaId != null &&
                widget.initialMateriaId!.isNotEmpty) ||
            (widget.initialClaseId != null &&
                widget.initialClaseId!.isNotEmpty));

    return SessionWrapper(
      child: Scaffold(
        appBar: AppTopBar(
          title: _isEditMode ? 'Editar aviso' : 'Nuevo aviso',
          actions: [
            AppAction(
              icon: Icons.help_outline,
              label: 'Ayuda',
              onPressed: _showHelpDialog,
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: ContentFrame(
                  form: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isLockedContext || _isEditMode)
                        _buildContextChipBar(),
                      _buildSectionLabel('1. Tipo de aviso'),
                      const SizedBox(height: AppSpacing.sm),
                      _buildTipoSelectorGrid(),
                      const SizedBox(height: AppSpacing.lg),
                      _buildSectionLabel('2. Destinatarios'),
                      const SizedBox(height: AppSpacing.sm),
                      if (!_isEditMode && _materias.isNotEmpty)
                        _buildAlcanceCard(),
                      if (!_todasLasMaterias) ...[
                        if (!_isEditMode && _materias.isNotEmpty)
                          const SizedBox(height: AppSpacing.md),
                        _buildMateriaYGrupoSelector(),
                      ],
                      const SizedBox(height: AppSpacing.lg),
                      _buildSectionLabel('3. Contenido del aviso'),
                      const SizedBox(height: AppSpacing.sm),
                      AppTextField(
                        label: 'Título del aviso',
                        hint:
                            'Ej. Entrega de proyecto final / Suspensión de sesión',
                        controller: _tituloCtrl,
                        maxLength: 200,
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      AppTextField(
                        label: 'Mensaje',
                        hint: 'Escribe los detalles para tus alumnos...',
                        controller: _mensajeCtrl,
                        maxLines: 5,
                        maxLength: 2000,
                        keyboardType: TextInputType.multiline,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _buildResumen(),
                      const SizedBox(height: AppSpacing.md),
                    ],
                  ),
                ),
              ),
            ),
            // Barra de acción fija (queda sobre el teclado).
            Material(
              elevation: 8,
              color: Theme.of(context).colorScheme.surface,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: PrimaryButton(
                    label: _isPublicando
                        ? 'Guardando...'
                        : (_isEditMode ? 'Guardar cambios' : 'Publicar aviso'),
                    icon:
                        _isEditMode ? Icons.save_outlined : Icons.send_outlined,
                    expand: true,
                    loading: _isPublicando,
                    onPressed: _guardar,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContextChipBar() {
    final materiaLabel =
        (_materiaSeleccionada?['nombre'] ?? widget.initialMateriaNombre ?? '')
            .toString();
    final grupoLabel = _grupoSeleccionado;
    if (materiaLabel.isEmpty && (grupoLabel == null || grupoLabel.isEmpty)) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(Icons.class_outlined, color: scheme.primary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              [
                if (materiaLabel.isNotEmpty) materiaLabel,
                if (grupoLabel != null && grupoLabel.isNotEmpty)
                  'Grupo $grupoLabel',
              ].join(' · '),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTipoSelectorGrid() {
    final scheme = Theme.of(context).colorScheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 480 ? 4 : 2;
        final itemWidth =
            ((constraints.maxWidth - AppSpacing.xs * (cols - 1)) / cols)
                .floorToDouble();
        return Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            for (final meta in AnuncioHelper.tipos)
              SizedBox(
                width: itemWidth,
                child: Semantics(
                  button: true,
                  selected: _tipo == meta.key,
                  label: 'Tipo: ${meta.label}',
                  excludeSemantics: true,
                  onTap: () => setState(() => _tipo = meta.key),
                  child: Material(
                    color: _tipo == meta.key
                        ? scheme.surfaceContainer
                        : scheme.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      side: BorderSide(
                        color: _tipo == meta.key
                            ? meta.color
                            : scheme.outlineVariant,
                        width: _tipo == meta.key ? 2 : 1,
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      onTap: () => setState(() => _tipo = meta.key),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 56),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.xs),
                          child: Row(
                            children: [
                              Icon(meta.icon, color: meta.color),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  meta.label,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelLarge
                                      ?.copyWith(color: sem.onStatusText),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildAlcanceCard() {
    // Material (no Container decorado): los ListTile pintan tinta sobre él.
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: Column(
        children: [
          RadioListTile<bool>(
            value: true,
            groupValue: _todasLasMaterias,
            onChanged: (v) {
              setState(() {
                _todasLasMaterias = true;
                _materiaSeleccionada = null;
                _grupoSeleccionado = null;
                _claseIdSeleccionada = null;
                _grupos = [];
              });
            },
            activeColor: AppColors.primary,
            title: const Text(
              'Todos mis grupos de todas las materias',
              style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: AppFontSize.bodyMedium),
            ),
            subtitle: const Text(
              'Publica el aviso para todos tus alumnos activos',
              style: TextStyle(fontSize: AppFontSize.bodySmall),
            ),
          ),
          Divider(height: 1, color: Colors.grey.shade200),
          RadioListTile<bool>(
            value: false,
            groupValue: _todasLasMaterias,
            onChanged: (v) => setState(() => _todasLasMaterias = false),
            activeColor: AppColors.primary,
            title: const Text(
              'Una materia o grupo específico',
              style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: AppFontSize.bodyMedium),
            ),
            subtitle: const Text(
              'Elige exactamente la materia y el grupo destinatario',
              style: TextStyle(fontSize: AppFontSize.bodySmall),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMateriaYGrupoSelector() {
    if (_loadingMaterias) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    if (_materias.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Text(
          _claseIdSeleccionada != null
              ? 'Clase seleccionada${_grupoSeleccionado != null ? " (Grupo $_grupoSeleccionado)" : ""}.'
              : 'No se encontraron materias disponibles.',
          style: TextStyle(
              color: Colors.grey[700], fontSize: AppFontSize.bodyMedium),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          value: _materiaSeleccionada?['id']?.toString(),
          isExpanded: true,
          decoration: _inputDecoration('Materia', 'Selecciona una materia'),
          items: _materias
              .map(
                (m) => DropdownMenuItem<String>(
                  value: m['id'].toString(),
                  child: Text(
                    m['nombre'].toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: (val) {
            if (val == null) return;
            final found = _materias.firstWhere(
              (m) => m['id'].toString() == val,
              orElse: () => _materias.first,
            );
            _onMateriaChanged(found);
          },
        ),
        if (_materiaSeleccionada != null) ...[
          const SizedBox(height: 14),
          if (_loadingGrupos)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            )
          else
            DropdownButtonFormField<String?>(
              value: _grupos.any((g) => g['grupo'] == _grupoSeleccionado)
                  ? _grupoSeleccionado
                  : null,
              isExpanded: true,
              decoration: _inputDecoration('Grupo destino', 'Elige un grupo'),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text(
                    'Todos los grupos de esta materia',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ..._grupos.map(
                  (g) => DropdownMenuItem<String?>(
                    value: g['grupo'].toString(),
                    child: Text(
                      'Grupo ${g['grupo']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              onChanged: (val) {
                if (val == null) {
                  _selectGrupo(null);
                  return;
                }
                final hit = _grupos.firstWhere(
                  (g) => g['grupo'].toString() == val,
                  orElse: () => {'grupo': val, 'clase_id': ''},
                );
                _selectGrupo(hit);
              },
            ),
        ],
      ],
    );
  }

  void _showHelpDialog() {
    AppDialog.show<void>(
      context,
      title: 'Ayuda sobre avisos',
      content: const Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('1. Elige el tipo de aviso (Aviso, Tarea, Examen o Urgente).'),
          SizedBox(height: AppSpacing.xs),
          Text(
              '2. Selecciona si aplica a todas tus materias, a una materia o a un grupo específico.'),
          SizedBox(height: AppSpacing.xs),
          Text(
              '3. Podrás editar o eliminar cualquiera de tus avisos en todo momento.'),
        ],
      ),
      actions: [
        Builder(
          builder: (ctx) => TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Entendido'),
          ),
        ),
      ],
    );
  }

  Widget _buildResumen() {
    String destino;
    if (_todasLasMaterias) {
      destino = 'Todos mis grupos de todas las materias';
    } else if (_materiaSeleccionada != null) {
      final nom = _materiaSeleccionada!['nombre'].toString();
      destino = _grupoSeleccionado == null
          ? 'Todos los grupos de $nom'
          : 'Grupo $_grupoSeleccionado · $nom';
    } else if (_claseIdSeleccionada != null) {
      destino = _grupoSeleccionado != null
          ? 'Grupo $_grupoSeleccionado'
          : 'Clase seleccionada';
    } else {
      return const SizedBox.shrink();
    }

    final meta = AnuncioHelper.metaFor(_tipo);
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: meta.color),
      ),
      child: Row(
        children: [
          Icon(meta.icon, color: meta.color),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Se publicará como: ${meta.label}', style: t.titleSmall),
                Text(destino, style: t.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionLabel(String text) {
    return Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }

  InputDecoration _inputDecoration(String label, String hint) {
    return InputDecoration(labelText: label, hintText: hint);
  }

  @override
  void dispose() {
    _tituloCtrl.dispose();
    _mensajeCtrl.dispose();
    super.dispose();
  }
}
