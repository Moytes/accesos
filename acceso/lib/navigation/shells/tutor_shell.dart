import 'package:flutter/material.dart';
import '../../models/alumno_riesgo.dart';
import '../../screens/alumnos_riesgo_screen.dart';
import '../../screens/justificantes_tutor_screen.dart';
import '../../screens/materias.dart';
import '../../screens/noticias_screen.dart';
import '../../screens/profile_screen.dart';
import '../../service/api_result.dart';
import '../../service/api_service.dart';
import '../../service/session_service.dart';
import '../../theme/app_spacing.dart';
import '../../ui/ui.dart';
import '../../widgets/lista_asistencia_dialog.dart';
import 'shell_widgets.dart';

/// Navegación del Tutor: Inicio · Grupos · Justificantes · Más.
/// (El tutor NO tiene Psicología, QR ni edición de asistencia: solo lectura.)
class TutorShell extends StatefulWidget {
  const TutorShell({
    super.key,
    required this.userId,
    this.nombre,
    this.initialIndex = 0,
  });

  /// Pestaña inicial (útil para pruebas).
  final int initialIndex;

  final String userId;
  final String? nombre;

  @override
  State<TutorShell> createState() => _TutorShellState();
}

class _TutorShellState extends State<TutorShell> {
  final ApiService _api = ApiService();
  ApiResult<List<Map<String, dynamic>>>? _grupos; // null = cargando
  ApiResult<List<AlumnoEnRiesgo>>? _alertas; // null = cargando
  int _pendientes = 0;

  @override
  void initState() {
    super.initState();
    SessionService().recordActivity();
    _cargarGrupos();
    _cargarPendientes();
    _cargarAlertas();
  }

  Future<void> _cargarAlertas() async {
    if (mounted) setState(() => _alertas = null);
    final r = await _api.getAlertasFaltasTutorResult(widget.userId);
    if (mounted) setState(() => _alertas = r);
  }

  Future<void> _cargarGrupos() async {
    if (mounted) setState(() => _grupos = null);
    final r = await _api.getGruposByTutorResult(widget.userId);
    if (mounted) setState(() => _grupos = r);
  }

  Future<void> _cargarPendientes() async {
    final c = await _api.contarJustificantesPendientesTutor(widget.userId);
    if (mounted) setState(() => _pendientes = c);
  }

  void _push(Widget screen) {
    SessionService().recordActivity();
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return RoleShell(
      title: 'CONTROL+',
      subtitle: widget.nombre,
      userId: widget.userId,
      nombre: widget.nombre,
      currentRole: 'tutor',
      initialIndex: widget.initialIndex,
      actions: [
        AppAction(
          icon: Icons.download,
          label: 'Lista oficial',
          onPressed: () =>
              tutorDescargarListaOficial(context, _grupos?.data ?? const []),
        ),
        AppAction(
          icon: Icons.refresh,
          label: 'Actualizar',
          onPressed: () {
            _cargarGrupos();
            _cargarPendientes();
            _cargarAlertas();
          },
        ),
      ],
      onDestinationSelected: (_) => _cargarPendientes(),
      destinations: [
        RoleDestination(
          icon: Icons.home_outlined,
          selectedIcon: Icons.home,
          label: 'Inicio',
          builder: (_) => AsyncView<List<Map<String, dynamic>>>(
            result: _grupos,
            onRetry: _cargarGrupos,
            isEmpty: (_) => false,
            builder: (context, grupos) => _TutorInicioTab(
              userId: widget.userId,
              nombre: widget.nombre ?? 'Tutor',
              grupos: grupos,
              pendientes: _pendientes,
              alertas: _alertas,
              onRetryAlertas: _cargarAlertas,
              onRefresh: () async {
                await _cargarGrupos();
                await _cargarPendientes();
                await _cargarAlertas();
              },
            ),
          ),
        ),
        RoleDestination(
          icon: Icons.groups_outlined,
          selectedIcon: Icons.groups,
          label: 'Grupos',
          builder: (_) => AsyncView<List<Map<String, dynamic>>>(
            result: _grupos,
            onRetry: _cargarGrupos,
            emptyIcon: Icons.groups_outlined,
            emptyTitle: 'No tienes grupos asignados',
            builder: (context, grupos) => RefreshIndicator(
              semanticsLabel: 'Actualizar',
              onRefresh: _cargarGrupos,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  ContentFrame(
                    child: Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (var i = 0; i < grupos.length; i++) ...[
                            if (i > 0) const Divider(height: 1),
                            AppListTile(
                              leading: const Icon(Icons.groups),
                              title:
                                  'Grupo ${grupos[i]['grupo'] ?? 'Sin nombre'}',
                              subtitle: 'Toca para ver materias',
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => _push(MateriasScreen(
                                grupo: grupos[i]['grupo'] ?? '',
                                soloLectura: true,
                              )),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        RoleDestination(
          icon: Icons.description_outlined,
          selectedIcon: Icons.description,
          label: 'Justificantes',
          badge: _pendientes,
          builder: (_) => JustificantesTutorScreen(
            tutorId: widget.userId,
            nombreTutor: widget.nombre,
            embedded: true,
          ),
        ),
        RoleDestination(
          icon: Icons.more_horiz,
          label: 'Más',
          builder: (_) => MoreTab(
            userId: widget.userId,
            items: [
              MoreItem(
                icon: Icons.newspaper_outlined,
                title: 'Noticias',
                onTap: () => _push(const NoticiasFeedScreen()),
              ),
              MoreItem(
                icon: Icons.account_circle_outlined,
                title: 'Perfil',
                onTap: () => _push(ProfileScreen(
                  userId: widget.userId,
                  nombre: widget.nombre,
                )),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Elige grupo y clase y abre la descarga de la lista oficial de asistencia.
Future<T?> _elegirOpcion<T>(
  BuildContext context, {
  required String titulo,
  required List<T> opciones,
  required String Function(T) etiqueta,
}) {
  return AppBottomSheet.show<T>(
    context,
    title: titulo,
    builder: (ctx) => Column(
      children: [
        for (final o in opciones)
          AppListTile(title: etiqueta(o), onTap: () => Navigator.pop(ctx, o)),
      ],
    ),
  );
}

/// Elige grupo -> clase y abre la descarga de la lista oficial.
Future<void> tutorDescargarListaOficial(
  BuildContext context,
  List<Map<String, dynamic>> grupos,
) async {
  final messenger = ScaffoldMessenger.of(context);
  if (grupos.isEmpty) {
    messenger.showSnackBar(
      const SnackBar(content: Text('No tienes grupos asignados.')),
    );
    return;
  }
  Map<String, dynamic>? grupo = grupos.first;
  if (grupos.length > 1) {
    grupo = await _elegirOpcion<Map<String, dynamic>>(
      context,
      titulo: 'Elige el grupo',
      opciones: grupos,
      etiqueta: (g) => 'Grupo ${g['grupo'] ?? g['codigo'] ?? 'Sin nombre'}',
    );
  }
  if (grupo == null || !context.mounted) return;
  final nombreGrupo = (grupo['grupo'] ?? grupo['codigo'] ?? '').toString();

  final r = await ApiService().getMateriasByGrupoResult(nombreGrupo);
  if (!context.mounted) return;
  final clases = r.data;
  if (clases == null) {
    messenger.showSnackBar(SnackBar(
      content: Text(r.userMessage),
      backgroundColor: Theme.of(context).colorScheme.error,
    ));
    return;
  }
  if (clases.isEmpty) {
    messenger.showSnackBar(const SnackBar(
        content: Text('Este grupo no tiene clases registradas.')));
    return;
  }
  final clase = await _elegirOpcion<Map<String, dynamic>>(
    context,
    titulo: 'Elige la clase de $nombreGrupo',
    opciones: clases,
    etiqueta: (c) => (c['nombre'] ?? c['materia'] ?? 'Clase').toString(),
  );
  if (clase == null || !context.mounted) return;
  await mostrarDialogoListaAsistencia(
    context,
    claseId: (clase['id'] ?? clase['clase_id'] ?? '').toString(),
    titulo: '${clase['nombre'] ?? 'Clase'} · $nombreGrupo',
  );
}

class _TutorInicioTab extends StatelessWidget {
  const _TutorInicioTab({
    required this.userId,
    required this.nombre,
    required this.grupos,
    required this.pendientes,
    required this.alertas,
    required this.onRetryAlertas,
    required this.onRefresh,
  });

  final ApiResult<List<AlumnoEnRiesgo>>? alertas;
  final VoidCallback onRetryAlertas;

  final Future<void> Function() onRefresh;

  final String userId;
  final String nombre;
  final List<Map<String, dynamic>> grupos;
  final int pendientes;

  void _verTodos(BuildContext context) {
    SessionService().recordActivity();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AlumnosRiesgoScreen(tutorId: userId)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = RoleShellScope.of(context);
    return ShellScrollBody(
      onRefresh: onRefresh,
      children: [
        ShellWelcomeCard(
          userId: userId,
          nombre: nombre,
          subtitle:
              'Tutor · ${grupos.length} ${grupos.length == 1 ? 'grupo' : 'grupos'}',
        ),
        const SizedBox(height: AppSpacing.md),
        KpiGrid(children: [
          KpiCard(
            label: grupos.length == 1 ? 'Grupo' : 'Grupos',
            value: '${grupos.length}',
            icon: Icons.groups,
            onTap: () => scope.select(1),
          ),
          KpiCard(
            label: 'Alumnos en riesgo',
            value: alertas?.data == null ? '–' : '${alertas!.data!.length}',
            icon: Icons.warning_amber_rounded,
            onTap: () => _verTodos(context),
          ),
          KpiCard(
            label: 'Justificantes pendientes',
            value: '$pendientes',
            icon: Icons.description,
            onTap: () => scope.select(2),
          ),
        ]),
        const SizedBox(height: AppSpacing.md),
        _AlertasFaltasSection(
          alertas: alertas,
          onRetry: onRetryAlertas,
          onVerTodos: () => _verTodos(context),
        ),
        const SizedBox(height: AppSpacing.md),
        const SectionHeader(title: 'Accesos rápidos'),
        ShellQuickLinks(links: [
          ShellQuickLink(
            icon: Icons.groups_outlined,
            title: 'Mis grupos',
            subtitle: 'Asistencia en solo lectura',
            onTap: () => scope.select(1),
          ),
          ShellQuickLink(
            icon: Icons.description_outlined,
            title: 'Revisar justificantes',
            badge: pendientes,
            onTap: () => scope.select(2),
          ),
          ShellQuickLink(
            icon: Icons.download_outlined,
            title: 'Lista oficial de asistencia',
            onTap: () => tutorDescargarListaOficial(context, grupos),
          ),
        ]),
      ],
    );
  }
}

/// Alumnos con asistencia menor al umbral: hasta 5 filas + "Ver todos".
/// Solo lectura; cada fila abre la ficha del alumno.
class _AlertasFaltasSection extends StatelessWidget {
  const _AlertasFaltasSection({
    required this.alertas,
    required this.onRetry,
    required this.onVerTodos,
  });

  static const int maxVisibles = 5;

  final ApiResult<List<AlumnoEnRiesgo>>? alertas;
  final VoidCallback onRetry;
  final VoidCallback onVerTodos;

  @override
  Widget build(BuildContext context) {
    final data = alertas?.data;
    final conDatos =
        alertas != null && alertas!.isSuccess && (data ?? []).isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Asistencia menor a 80 %',
          actionLabel: conDatos ? 'Ver todos' : null,
          onAction: conDatos ? onVerTodos : null,
        ),
        if (!conDatos)
          // Carga / vacío / error: AsyncView necesita altura acotada.
          Card(
            child: SizedBox(
              // Alto acotado para AsyncView; escala con el tamaño de texto.
              height: (alertas == null ? 180.0 : 300.0) *
                  MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 3.0),
              child: AsyncView<List<AlumnoEnRiesgo>>(
                result: alertas,
                onRetry: onRetry,
                skeletonRows: 3,
                emptyIcon: Icons.verified_outlined,
                emptyTitle: 'Sin alumnos en riesgo',
                emptyMessage: 'Todos tus alumnos tienen 80 % o más.',
                builder: (_, __) => const SizedBox.shrink(),
              ),
            ),
          )
        else ...[
          if (alertas!.fromCache)
            const Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text('Sin conexión: mostrando datos guardados.'),
            ),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < data!.length && i < maxVisibles; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  AlumnoRiesgoTile(
                    alumno: data[i],
                    onTap: () => abrirFichaAlumnoEnRiesgo(context, data[i]),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
