import 'package:flutter/material.dart';
import '../../screens/alumnos.dart' show AsistenciaItem;
import '../../screens/calificaciones_screens.dart';
import '../../screens/entradas_salidas.dart';
import '../../screens/justificantes_alumno_screen.dart';
import '../../screens/noticias_screen.dart';
import '../../screens/notificaciones_screen.dart';
import '../../screens/profile_screen.dart';
import '../../screens/psicologia_screens.dart';
import '../../service/api_service.dart';
import '../../service/session_service.dart';
import '../../theme/app_spacing.dart';
import '../../ui/ui.dart';
import '../../widgets/common_widgets.dart';
import 'shell_widgets.dart';

/// Navegación del Alumno: Inicio · Asistencia · Justificantes · Avisos · Más.
/// (El alumno NO tiene Clases, ni pase QR de clase, ni edición de asistencia.)
class AlumnoShell extends StatefulWidget {
  const AlumnoShell({super.key, required this.userId, this.nombre});

  final String userId;
  final String? nombre;

  @override
  State<AlumnoShell> createState() => _AlumnoShellState();
}

class _AlumnoShellState extends State<AlumnoShell> {
  final ApiService _api = ApiService();
  int _noLeidos = 0;

  @override
  void initState() {
    super.initState();
    SessionService().recordActivity();
    _cargarContador();
  }

  Future<void> _cargarContador() async {
    try {
      final c = await _api.contarAnunciosNoLeidos(widget.userId);
      if (mounted) setState(() => _noLeidos = c);
    } catch (e) {
      debugPrint('Error cargando contador de avisos: $e');
    }
  }

  String get _primerNombre {
    final n = (widget.nombre ?? '').trim();
    return n.isEmpty ? 'Usuario' : n.split(' ').first;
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
      currentRole: 'alumno',
      onDestinationSelected: (_) => _cargarContador(),
      destinations: [
        RoleDestination(
          icon: Icons.home_outlined,
          selectedIcon: Icons.home,
          label: 'Inicio',
          builder: (_) => _AlumnoInicioTab(
            userId: widget.userId,
            primerNombre: _primerNombre,
            noLeidos: _noLeidos,
          ),
        ),
        RoleDestination(
          icon: Icons.fact_check_outlined,
          selectedIcon: Icons.fact_check,
          label: 'Asistencia',
          builder: (_) => _AlumnoAsistenciaTab(userId: widget.userId),
        ),
        RoleDestination(
          icon: Icons.description_outlined,
          selectedIcon: Icons.description,
          label: 'Justificantes',
          builder: (_) => JustificantesAlumnoScreen(
            userId: widget.userId,
            embedded: true,
          ),
        ),
        RoleDestination(
          icon: Icons.campaign_outlined,
          selectedIcon: Icons.campaign,
          label: 'Avisos',
          badge: _noLeidos,
          builder: (_) => NotificacionesScreen(
            userId: widget.userId,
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
                icon: Icons.school_outlined,
                title: 'Kárdex',
                onTap: () => _push(KardexAlumnoScreen(
                  alumnoId: widget.userId,
                  nombreAlumno: widget.nombre,
                )),
              ),
              MoreItem(
                icon: Icons.psychology_outlined,
                title: 'Psicología',
                subtitle: 'Mis citas',
                onTap: () => _push(CitasAlumnoScreen(
                  alumnoId: widget.userId,
                  nombreAlumno: widget.nombre,
                )),
              ),
              MoreItem(
                icon: Icons.newspaper_outlined,
                title: 'Noticias',
                onTap: () => _push(const NoticiasFeedScreen()),
              ),
              MoreItem(
                icon: Icons.door_sliding_outlined,
                title: 'Mis registros',
                subtitle: 'Entradas y salidas',
                onTap: () => _push(EntradasSalidasScreen(
                  userIdFilter: widget.userId,
                  allowExport: false,
                )),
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

class _AlumnoInicioTab extends StatelessWidget {
  const _AlumnoInicioTab({
    required this.userId,
    required this.primerNombre,
    required this.noLeidos,
  });

  final String userId;
  final String primerNombre;
  final int noLeidos;

  @override
  Widget build(BuildContext context) {
    final scope = RoleShellScope.of(context);
    return ShellScrollBody(
      children: [
        ShellWelcomeCard(
          userId: userId,
          nombre: primerNombre,
          qrLabel: 'QR para pase de lista',
        ),
        const SizedBox(height: AppSpacing.md),
        const SectionHeader(title: 'Accesos rápidos'),
        ShellQuickLinks(links: [
          ShellQuickLink(
            icon: Icons.fact_check_outlined,
            title: 'Mi asistencia',
            subtitle: 'Porcentaje y faltas por materia',
            onTap: () => scope.select(1),
          ),
          ShellQuickLink(
            icon: Icons.description_outlined,
            title: 'Mis justificantes',
            onTap: () => scope.select(2),
          ),
          ShellQuickLink(
            icon: Icons.campaign_outlined,
            title: 'Avisos de profesores',
            subtitle: noLeidos > 0
                ? 'Tienes $noLeidos ${noLeidos == 1 ? 'aviso nuevo' : 'avisos nuevos'}'
                : 'Consulta avisos, tareas y exámenes de tus clases',
            badge: noLeidos,
            onTap: () => scope.select(3),
          ),
        ]),
      ],
    );
  }
}

class _AlumnoAsistenciaTab extends StatefulWidget {
  const _AlumnoAsistenciaTab({required this.userId});

  final String userId;

  @override
  State<_AlumnoAsistenciaTab> createState() => _AlumnoAsistenciaTabState();
}

class _AlumnoAsistenciaTabState extends State<_AlumnoAsistenciaTab> {
  final ApiService _api = ApiService();
  bool _loading = true;
  String? _grupo;
  List<Map<String, dynamic>> _materias = [];

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    await SessionService().recordActivity();
    if (mounted) setState(() => _loading = true);
    try {
      final datos = await _api.getDatosEstudiante(widget.userId);
      if (!mounted) return;
      setState(() {
        _grupo = datos?['grupo'] as String?;
        _materias = ((datos?['materias'] as List<dynamic>?) ?? const [])
            .cast<Map<String, dynamic>>();
        _loading = false;
      });
    } catch (e) {
      debugPrint('Error al cargar datos del estudiante: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final t = Theme.of(context).textTheme;
    return ShellScrollBody(
      onRefresh: _cargar,
      children: [
        SectionHeader(
          title: 'Registro de asistencias',
          subtitle: _grupo != null ? 'Grupo $_grupo' : null,
        ),
        const SizedBox(height: AppSpacing.xs),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: _materias.isEmpty
                ? const StateMessageView(
                    icon: Icons.school_outlined,
                    title: 'No hay materias registradas',
                    message: 'Contacta con tu tutor',
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < _materias.length; i++)
                        AsistenciaItem(
                          userId: widget.userId,
                          materia: _materias[i]['nombre'] ?? 'Sin nombre',
                          claseId: _materias[i]['id'] ?? '',
                          porcentaje: '${_materias[i]['porcentaje']}%',
                          isLast: i == _materias.length - 1,
                          grupo: _grupo ?? 'Sin grupo',
                          docente: _materias[i]['docente'],
                        ),
                    ],
                  ),
          ),
        ),
        if (_materias.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              'Toca una materia para ver el detalle de tus faltas.',
              style: t.bodySmall,
            ),
          ),
      ],
    );
  }
}
