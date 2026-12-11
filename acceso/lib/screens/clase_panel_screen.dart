import 'package:flutter/material.dart';
import '../service/session_service.dart';
import '../service/session_wrapper.dart';
import '../ui/ui.dart';
import '../widgets/lista_asistencia_dialog.dart';
import 'alumnos_materia.dart';
import 'asistencias_materias_screen.dart';
import 'calificaciones_screens.dart';
import 'iniciar_clase_lector_screen.dart';
import 'justificantes_profesor_screen.dart';
import 'qralumnos.dart';
import 'temas_clase_screen.dart';

/// Panel de una clase (materia + grupo) del Profesor con pestañas:
/// Asistencia · Temas · Calificaciones · Alumnos · Justificantes.
class ClasePanelScreen extends StatefulWidget {
  const ClasePanelScreen({
    super.key,
    required this.claseId,
    required this.materiaNombre,
    required this.grupo,
    this.materiaId,
    this.initialTab = 0,
  });

  final String claseId;
  final String materiaNombre;
  final String grupo;

  /// Id real de la materia (para el listado de alumnos por grupo/materia).
  final String? materiaId;
  final int initialTab;

  @override
  State<ClasePanelScreen> createState() => _ClasePanelScreenState();
}

class _ClasePanelScreenState extends State<ClasePanelScreen>
    with SingleTickerProviderStateMixin {
  static const _tabs = [
    'Asistencia',
    'Temas',
    'Calificaciones',
    'Alumnos',
    'Justificantes',
  ];

  late final TabController _tabController = TabController(
    length: _tabs.length,
    vsync: this,
    initialIndex: widget.initialTab.clamp(0, _tabs.length - 1),
  );
  int _refresh = 0; // cambia la llave de las pestañas para recargarlas

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String get _titulo => '${widget.materiaNombre} · ${widget.grupo}';

  @override
  Widget build(BuildContext context) {
    final profesorId = SessionService().userId ?? '';
    return SessionWrapper(
      child: Scaffold(
        appBar: AppTopBar(
          title: widget.materiaNombre,
          subtitle: 'Grupo ${widget.grupo}',
          actions: [
            AppAction(
              icon: Icons.sensors,
              label: 'Iniciar en el lector',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => IniciarClaseLectorScreen(
                    claseId: widget.claseId,
                    nombreMateria: widget.materiaNombre,
                    grupo: widget.grupo,
                  ),
                ),
              ),
            ),
            AppAction(
              icon: Icons.download,
              label: 'Lista oficial',
              onPressed: () => mostrarDialogoListaAsistencia(
                context,
                claseId: widget.claseId,
                titulo: _titulo,
              ),
            ),
            AppAction(
              icon: Icons.qr_code_2,
              label: 'Pase QR de clase',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ClaseQrScreen(
                    claseId: widget.claseId,
                    nombreMateria: widget.materiaNombre,
                    grupo: widget.grupo,
                  ),
                ),
              ),
            ),
            // Tercera acción: va al menú de desbordamiento.
            AppAction(
              icon: Icons.refresh,
              label: 'Actualizar',
              onPressed: () => setState(() => _refresh++),
            ),
          ],
          bottom: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [for (final t in _tabs) Tab(text: t)],
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            AsistenciasMateriasScreen(
              key: ValueKey('asistencia-$_refresh'),
              claseId: widget.claseId,
              nombreMateria: widget.materiaNombre,
              grupo: widget.grupo,
              embedded: true,
            ),
            TemasClaseScreen(
              key: ValueKey('temas-$_refresh'),
              claseId: widget.claseId,
              titulo: _titulo,
              embedded: true,
            ),
            CalificacionesClaseScreen(
              key: ValueKey('calif-$_refresh'),
              claseId: widget.claseId,
              nombreMateria: widget.materiaNombre,
              grupo: widget.grupo,
              embedded: true,
            ),
            AlumnosMateriaScreen(
              key: ValueKey('alumnos-$_refresh'),
              materiaId: widget.claseId,
              materiaNombre: widget.materiaNombre,
              grupo: widget.grupo,
              materiaRealId: widget.materiaId,
              embedded: true,
            ),
            JustificantesProfesorScreen(
              key: ValueKey('just-$_refresh'),
              profesorId: profesorId,
              materiaNombre: widget.materiaNombre,
              grupo: widget.grupo,
              claseId: widget.claseId,
              embedded: true,
            ),
          ],
        ),
      ),
    );
  }
}
