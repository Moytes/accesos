import 'package:flutter/material.dart';
import '../../screens/avisos_profesor_screen.dart';
import '../../screens/grupos_screen.dart';
import '../../screens/justificantes_profesor_screen.dart';
import '../../screens/noticias_screen.dart';
import '../../screens/pedir_salon_screen.dart';
import '../../screens/profile_screen.dart';
import '../../service/api_service.dart';
import '../../service/session_service.dart';
import '../../ui/ui.dart';
import '../../widgets/common_widgets.dart';
import 'profesor_hoy_tab.dart';
import 'shell_widgets.dart';

/// Navegación del Profesor: Hoy · Clases · Justificantes · Avisos · Más.
/// (El profesor NO tiene Citas/Psicología.)
class ProfesorShell extends StatefulWidget {
  const ProfesorShell({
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
  State<ProfesorShell> createState() => _ProfesorShellState();
}

class _ProfesorShellState extends State<ProfesorShell> {
  final ApiService _api = ApiService();
  bool _loadingMaterias = true;
  List<Map<String, dynamic>> _materias = [];
  int _noLeidos = 0;
  final Map<String, int> _pendientes = {};

  @override
  void initState() {
    super.initState();
    SessionService().recordActivity();
    _cargarMaterias();
    _cargarContador();
  }

  Future<void> _cargarMaterias() async {
    setState(() => _loadingMaterias = true);
    try {
      final materias = await _api.getMateriasByProfesor(widget.userId);
      if (!mounted) return;
      setState(() {
        _materias = [
          for (final m in materias)
            {'id': m['id'], 'nombre': m['nom_mat'] ?? 'Sin nombre'},
        ];
        _loadingMaterias = false;
      });
      _cargarPendientes();
    } catch (e) {
      debugPrint('Error al cargar materias: $e');
      if (mounted) setState(() => _loadingMaterias = false);
    }
  }

  /// Justificantes por revisar por materia (en el estado, no en build).
  Future<void> _cargarPendientes() async {
    final r = <String, int>{};
    for (final m in _materias) {
      final id = '${m['id']}';
      try {
        r[id] = await _api.getClaseIdAndCount(id);
      } catch (e) {
        debugPrint('Contador de justificantes no disponible: $e');
      }
    }
    if (mounted)
      setState(() => _pendientes
        ..clear()
        ..addAll(r));
  }

  Future<void> _cargarContador() async {
    try {
      final c = await _api.contarAnunciosNoLeidos(widget.userId);
      if (mounted) setState(() => _noLeidos = c);
    } catch (e) {
      debugPrint('Error cargando contador de avisos: $e');
    }
  }

  String get _nombre => widget.nombre ?? 'Profesor';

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
      currentRole: 'profesor',
      initialIndex: widget.initialIndex,
      onDestinationSelected: (_) => _cargarContador(),
      destinations: [
        RoleDestination(
          icon: Icons.today_outlined,
          selectedIcon: Icons.today,
          label: 'Hoy',
          builder: (_) => ProfesorHoyTab(
            userId: widget.userId,
            nombre: _nombre,
            onChanged: _cargarContador,
          ),
        ),
        RoleDestination(
          icon: Icons.class_outlined,
          selectedIcon: Icons.class_,
          label: 'Clases',
          builder: (_) => _ProfesorClasesTab(
            materias: _materias,
            pendientes: _pendientes,
            loading: _loadingMaterias,
            onRefresh: _cargarMaterias,
          ),
        ),
        RoleDestination(
          icon: Icons.description_outlined,
          selectedIcon: Icons.description,
          label: 'Justificantes',
          builder: (_) => JustificantesProfesorScreen(
            profesorId: widget.userId,
            materiaNombre: 'Todas mis clases',
            grupo: '',
            claseId: '',
            embedded: true,
          ),
        ),
        RoleDestination(
          icon: Icons.campaign_outlined,
          selectedIcon: Icons.campaign,
          label: 'Avisos',
          badge: _noLeidos,
          builder: (_) => _loadingMaterias
              ? const Center(child: CircularProgressIndicator())
              : AvisosProfesorScreen(
                  profesorId: widget.userId,
                  nombreProfesor: _nombre,
                  materias: _materias,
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
                icon: Icons.meeting_room_outlined,
                title: 'Solicitar salón',
                subtitle: 'Ver salones disponibles y reservar',
                onTap: () => _push(PedirSalonScreen(
                  profesorId: widget.userId,
                  nombreProfesor: _nombre,
                  numeroEmpleado: SessionService().numeroEmpleado,
                )),
              ),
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

/// Pestaña Clases: materias del profesor con acceso a sus grupos.
class _ProfesorClasesTab extends StatelessWidget {
  const _ProfesorClasesTab({
    required this.materias,
    required this.pendientes,
    required this.loading,
    required this.onRefresh,
  });

  final List<Map<String, dynamic>> materias;

  /// Justificantes por revisar por materia (cargados en el estado del shell).
  final Map<String, int> pendientes;
  final bool loading;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return ShellScrollBody(
      onRefresh: onRefresh,
      children: [
        const SectionHeader(title: 'Materias que impartes'),
        if (materias.isEmpty)
          const StateMessageView(
            icon: Icons.school_outlined,
            title: 'No hay materias asignadas',
            message: 'Contacta con el administrador',
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < materias.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  AppListTile(
                    leading: const Icon(Icons.class_outlined),
                    title: '${materias[i]['nombre']}',
                    subtitle: (pendientes['${materias[i]['id']}'] ?? 0) > 0
                        ? '${pendientes['${materias[i]['id']}']} justificantes por revisar'
                        : 'Grupos, asistencia, temas y calificaciones',
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      SessionService().recordActivity();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => GruposScreen(
                            materiaId: materias[i]['id'],
                            materiaNombre: materias[i]['nombre'],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
