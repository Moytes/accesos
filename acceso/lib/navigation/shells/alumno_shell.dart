import 'package:flutter/material.dart';
import '../../screens/calificaciones_screens.dart';
import '../../screens/entradas_salidas.dart';
import '../../screens/justificantes_alumno_screen.dart';
import '../../screens/noticias_screen.dart';
import '../../screens/notificaciones_screen.dart';
import '../../screens/profile_screen.dart';
import '../../screens/psicologia_screens.dart';
import '../../service/api_service.dart';
import '../../service/session_service.dart';
import '../../ui/ui.dart';
import 'alumno_asistencia_tab.dart';
import 'alumno_inicio_tab.dart';
import 'shell_widgets.dart';

/// Navegación del Alumno: Inicio · Asistencia · Justificantes · Avisos · Más.
/// (El alumno NO tiene Clases, ni pase QR de clase, ni edición de asistencia.)
class AlumnoShell extends StatefulWidget {
  const AlumnoShell({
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
      initialIndex: widget.initialIndex,
      onDestinationSelected: (_) => _cargarContador(),
      destinations: [
        RoleDestination(
          icon: Icons.home_outlined,
          selectedIcon: Icons.home,
          label: 'Inicio',
          builder: (_) => AlumnoInicioTab(
            userId: widget.userId,
            primerNombre: _primerNombre,
            onChanged: _cargarContador,
          ),
        ),
        RoleDestination(
          icon: Icons.fact_check_outlined,
          selectedIcon: Icons.fact_check,
          label: 'Asistencia',
          builder: (_) => AlumnoAsistenciaTab(userId: widget.userId),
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
