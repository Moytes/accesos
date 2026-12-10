import 'package:flutter/material.dart';
import '../service/api_result.dart';
import '../service/api_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/ui.dart';
import '../widgets/anuncio_helpers.dart';
import '../widgets/common_widgets.dart';
import 'crear_anuncio_screen.dart';

class AvisosProfesorScreen extends StatefulWidget {
  /// true: se muestra dentro de un RoleShell (sin AppBar ni SessionWrapper propios).
  final bool embedded;

  final String profesorId;
  final String? nombreProfesor;
  final List<Map<String, dynamic>> materias;
  final String? materiaId;
  final String? claseId;
  final String? materiaNombre;
  final String? grupo;

  const AvisosProfesorScreen({
    super.key,
    required this.profesorId,
    this.nombreProfesor,
    this.materias = const [],
    this.materiaId,
    this.claseId,
    this.materiaNombre,
    this.grupo,
    this.embedded = false,
  });

  @override
  State<AvisosProfesorScreen> createState() => _AvisosProfesorScreenState();
}

class _AvisosProfesorScreenState extends State<AvisosProfesorScreen> {
  final ApiService _api = ApiService();
  final TextEditingController _searchCtrl = TextEditingController();

  List<Map<String, dynamic>> _anuncios = [];
  List<Map<String, dynamic>> _materias = [];
  bool _isLoading = true;
  bool _fromCache = false;
  String _search = '';
  String _tipoFiltro = 'todos';
  String? _materiaFiltroId;
  String? _eliminandoId;

  bool get _esContextual =>
      (widget.claseId != null && widget.claseId!.isNotEmpty) ||
      (widget.materiaId != null && widget.materiaId!.isNotEmpty) ||
      (widget.grupo != null && widget.grupo!.isNotEmpty);

  @override
  void initState() {
    super.initState();
    _materias = List<Map<String, dynamic>>.from(widget.materias);
    _cargar();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    setState(() => _isLoading = true);

    final hasClase = widget.claseId != null && widget.claseId!.isNotEmpty;
    final list = await _api.getAnunciosByProfesor(
      widget.profesorId,
      materiaId: hasClase ? null : widget.materiaId,
      claseId: hasClase ? widget.claseId : null,
      grupo: hasClase ? null : widget.grupo,
    );
    final fromCache = _api.lastDataFromCache;

    if (!_esContextual && _materias.isEmpty && widget.profesorId.isNotEmpty) {
      final fetchedMats = await _api.getMateriasByProfesor(widget.profesorId);
      if (mounted && fetchedMats.isNotEmpty) {
        _materias = fetchedMats
            .map((m) => {
                  'id': m['id']?.toString() ?? '',
                  'nombre':
                      (m['nom_mat'] ?? m['nombre'] ?? 'Sin nombre').toString(),
                })
            .where((m) => (m['id'] as String).isNotEmpty)
            .toList();
      }
    }

    if (!mounted) return;
    setState(() {
      _anuncios = list;
      _fromCache = fromCache;
      _isLoading = false;
    });
  }

  List<Map<String, dynamic>> get _filtrados {
    final q = _search.trim().toLowerCase();
    return _anuncios.where((a) {
      final tipo = AnuncioHelper.normalizeTipo(a['tipo']?.toString());
      if (_tipoFiltro != 'todos' && tipo != _tipoFiltro) {
        return false;
      }
      if (!_esContextual &&
          _materiaFiltroId != null &&
          _materiaFiltroId!.isNotEmpty) {
        if ((a['materia_id']?.toString() ?? '') != _materiaFiltroId) {
          return false;
        }
      }
      if (q.isEmpty) return true;
      final titulo = (a['titulo'] ?? '').toString().toLowerCase();
      final mensaje = (a['mensaje'] ?? '').toString().toLowerCase();
      final materia = (a['materia_nombre'] ?? '').toString().toLowerCase();
      final grupo = (a['grupo'] ?? '').toString().toLowerCase();
      return titulo.contains(q) ||
          mensaje.contains(q) ||
          materia.contains(q) ||
          grupo.contains(q);
    }).toList();
  }

  int _contarPorTipo(String key) {
    final base = (!_esContextual &&
            _materiaFiltroId != null &&
            _materiaFiltroId!.isNotEmpty)
        ? _anuncios
            .where(
                (a) => (a['materia_id']?.toString() ?? '') == _materiaFiltroId)
            .toList()
        : _anuncios;
    if (key == 'todos') return base.length;
    return base
        .where((a) => AnuncioHelper.normalizeTipo(a['tipo']?.toString()) == key)
        .length;
  }

  Future<void> _abrirCrear({Map<String, dynamic>? existente}) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CrearAnuncioScreen(
          profesorId: widget.profesorId,
          nombreProfesor: widget.nombreProfesor ?? 'Profesor',
          materias: _materias,
          anuncioExistente: existente,
          initialMateriaId: existente == null ? widget.materiaId : null,
          initialClaseId: existente == null ? widget.claseId : null,
          initialGrupo: existente == null ? widget.grupo : null,
          initialMateriaNombre: existente == null ? widget.materiaNombre : null,
        ),
      ),
    );
    if (result == true && mounted) {
      await _cargar();
    }
  }

  Future<void> _confirmarEliminar(Map<String, dynamic> anuncio) async {
    final id = anuncio['id']?.toString() ?? '';
    final titulo = (anuncio['titulo'] ?? 'este aviso').toString();
    if (id.isEmpty) return;

    final confirm = await AppDialog.show<bool>(
      context,
      title: 'Eliminar aviso',
      content: Text(
        '¿Seguro que deseas eliminar "$titulo"? Los alumnos dejarán de verlo de inmediato.',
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
            child: const Text('Eliminar'),
          ),
        ),
      ],
    );

    if (confirm != true || !mounted) return;

    setState(() => _eliminandoId = id);
    final ok = await _api.eliminarAnuncio(id);
    if (!mounted) return;
    setState(() => _eliminandoId = null);

    if (ok) {
      setState(() {
        _anuncios.removeWhere((a) => a['id']?.toString() == id);
      });
      _aviso('Aviso eliminado correctamente');
    } else {
      _aviso(_api.lastError ?? 'No se pudo eliminar el aviso', error: true);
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

  Widget _tipoChip(String? tipo) {
    final meta = AnuncioHelper.metaFor(tipo);
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    return StatusChip.custom(
      label: meta.shortLabel,
      icon: meta.icon,
      accent: meta.color,
      textColor: sem.onStatusText,
    );
  }

  Widget _meta(IconData icon, String label) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: scheme.secondary),
        const SizedBox(width: AppSpacing.xxs),
        Flexible(
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    );
  }

  void _mostrarDetalle(Map<String, dynamic> anuncio) {
    final editado = AnuncioHelper.fueEditado(anuncio);
    final materia = (anuncio['materia_nombre'] ?? 'Materia').toString();
    final grupo = anuncio['grupo']?.toString();
    final leidos = (anuncio['total_leidos'] as num?)?.toInt() ?? 0;
    final t = Theme.of(context).textTheme;

    AppBottomSheet.show<void>(
      context,
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              _tipoChip(anuncio['tipo']?.toString()),
              if (editado)
                StatusChip.custom(
                  label: 'Editado',
                  icon: Icons.edit_outlined,
                  accent: Theme.of(ctx).colorScheme.outline,
                  textColor: Theme.of(ctx).colorScheme.onSurface,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            header: true,
            child:
                Text((anuncio['titulo'] ?? '').toString(), style: t.titleLarge),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              _meta(Icons.book_outlined, materia),
              _meta(
                Icons.groups_outlined,
                (grupo != null && grupo.isNotEmpty)
                    ? 'Grupo $grupo'
                    : 'Todos los grupos',
              ),
              _meta(Icons.visibility_outlined,
                  '$leidos ${leidos == 1 ? 'lectura' : 'lecturas'}'),
            ],
          ),
          const Divider(height: AppSpacing.lg),
          Text((anuncio['mensaje'] ?? '').toString(), style: t.bodyLarge),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Publicado: ${AnuncioHelper.formatFechaCompleta(anuncio['fecha_creacion'])}',
            style: t.bodySmall,
          ),
          if (editado)
            Text(
              'Última edición: ${AnuncioHelper.formatFechaCompleta(anuncio['updated_at'])}',
              style: t.bodySmall,
            ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: SecondaryButton(
                  label: 'Eliminar',
                  icon: Icons.delete_outline,
                  onPressed: () {
                    Navigator.pop(ctx);
                    _confirmarEliminar(anuncio);
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: PrimaryButton(
                  label: 'Editar',
                  icon: Icons.edit_outlined,
                  onPressed: () {
                    Navigator.pop(ctx);
                    _abrirCrear(existente: anuncio);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _materiasDisponiblesFiltro() {
    if (_materias.isNotEmpty) return _materias;
    final map = <String, String>{};
    for (final a in _anuncios) {
      final mid = a['materia_id']?.toString() ?? '';
      final nom = (a['materia_nombre'] ?? '').toString();
      if (mid.isNotEmpty && nom.isNotEmpty) {
        map[mid] = nom;
      }
    }
    return map.entries.map((e) => {'id': e.key, 'nombre': e.value}).toList();
  }

  @override
  Widget build(BuildContext context) {
    final subtitulo = _esContextual
        ? [
            if (widget.materiaNombre != null &&
                widget.materiaNombre!.isNotEmpty)
              widget.materiaNombre!,
            if (widget.grupo != null && widget.grupo!.isNotEmpty)
              'Grupo ${widget.grupo}',
          ].join(' · ')
        : 'Todos los grupos y materias';

    final scaffold = Scaffold(
      appBar: widget.embedded
          ? null
          : AppTopBar(
              title: _esContextual ? 'Avisos del grupo' : 'Mis avisos',
              subtitle: subtitulo.isEmpty ? null : subtitulo,
              actions: [
                AppAction(
                  icon: Icons.refresh,
                  label: 'Actualizar',
                  onPressed: _cargar,
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirCrear(),
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('Crear aviso'),
      ),
      body: AsyncView<List<Map<String, dynamic>>>(
        result: _isLoading
            ? null
            : ApiResult.success(
                _anuncios,
                fromCache: _fromCache,
                message: 'Mostrando avisos guardados en caché offline.',
              ),
        onRetry: _cargar,
        isEmpty: (_) => false,
        builder: (context, _) => _contenido(context),
      ),
    );
    return widget.embedded ? scaffold : SessionWrapper(child: scaffold);
  }

  Widget _contenido(BuildContext context) {
    final items = _filtrados;
    return RefreshIndicator(
      semanticsLabel: 'Actualizar',
      onRefresh: _cargar,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          ContentFrame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _filtros(context),
                const SizedBox(height: AppSpacing.sm),
                if (items.isEmpty)
                  StateMessageView(
                    icon: Icons.campaign_outlined,
                    title: _anuncios.isEmpty
                        ? 'Aún no has publicado avisos'
                        : 'Ningún aviso coincide con los filtros',
                    message: _anuncios.isEmpty
                        ? 'Usa "Crear aviso" para enviar uno a tus grupos.'
                        : null,
                  )
                else
                  for (final a in items) _tarjeta(context, a),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filtros(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final materiasFiltro = _materiasDisponiblesFiltro();
    final tipos = <(String, String, IconData)>[
      ('todos', 'Todos', Icons.list_alt),
      for (final m in AnuncioHelper.tipos) (m.key, m.shortLabel, m.icon),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_esContextual)
          Text(
            '${_anuncios.length} ${_anuncios.length == 1 ? 'aviso publicado' : 'avisos publicados'} en esta materia y grupo',
            style: t.bodyMedium,
          )
        else if (materiasFiltro.length > 1)
          DropdownButtonFormField<String?>(
            value: materiasFiltro.any((m) => m['id'] == _materiaFiltroId)
                ? _materiaFiltroId
                : null,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Filtrar por materia'),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('Todas las materias',
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              for (final m in materiasFiltro)
                DropdownMenuItem<String?>(
                  value: m['id']?.toString(),
                  child: Text(
                    (m['nombre'] ?? '').toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) => setState(() => _materiaFiltroId = v),
          ),
        const SizedBox(height: AppSpacing.sm),
        AppTextField(
          label: 'Buscar avisos',
          prefixIcon: Icons.search,
          controller: _searchCtrl,
          onChanged: (v) => setState(() => _search = v),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            for (final (key, label, icon) in tipos)
              ChoiceChip(
                avatar: Icon(icon, size: 18),
                label: Text('$label (${_contarPorTipo(key)})'),
                selected: _tipoFiltro == key,
                onSelected: (_) => setState(() => _tipoFiltro = key),
              ),
          ],
        ),
      ],
    );
  }

  Widget _tarjeta(BuildContext context, Map<String, dynamic> anuncio) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final id = anuncio['id']?.toString() ?? '';
    final editado = AnuncioHelper.fueEditado(anuncio);
    final materia = (anuncio['materia_nombre'] ?? 'Materia').toString();
    final grupo = anuncio['grupo']?.toString();
    final leidos = (anuncio['total_leidos'] as num?)?.toInt() ?? 0;
    final eliminando = _eliminandoId == id;

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _mostrarDetalle(anuncio),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _tipoChip(anuncio['tipo']?.toString()),
                  if (editado)
                    StatusChip.custom(
                      label: 'Editado',
                      icon: Icons.edit_outlined,
                      accent: scheme.outline,
                      textColor: scheme.onSurface,
                    ),
                  Text(
                    AnuncioHelper.formatFechaRelativa(
                        anuncio['fecha_creacion']),
                    style: t.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text((anuncio['titulo'] ?? '').toString(),
                  style: t.titleMedium?.copyWith(color: scheme.primary)),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                (anuncio['mensaje'] ?? '').toString(),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: t.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xxs,
                children: [
                  _meta(Icons.book_outlined, materia),
                  _meta(
                    Icons.groups_outlined,
                    (grupo != null && grupo.isNotEmpty)
                        ? 'Grupo $grupo'
                        : 'Todos los grupos',
                  ),
                  _meta(Icons.visibility_outlined,
                      '$leidos ${leidos == 1 ? 'lectura' : 'lecturas'}'),
                ],
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: AppSpacing.xs,
                  children: [
                    TextButton.icon(
                      onPressed: eliminando
                          ? null
                          : () => _abrirCrear(existente: anuncio),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Editar'),
                    ),
                    TextButton.icon(
                      onPressed:
                          eliminando ? null : () => _confirmarEliminar(anuncio),
                      icon: eliminando
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.delete_outline),
                      label: const Text('Eliminar'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
