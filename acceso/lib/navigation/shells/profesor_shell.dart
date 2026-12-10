import 'package:flutter/material.dart';
import '../../screens/avisos_profesor_screen.dart';
import '../../screens/grupos_screen.dart';
import '../../screens/justificantes_profesor_screen.dart';
import '../../screens/noticias_screen.dart';
import '../../screens/pedir_salon_screen.dart';
import '../../screens/profile_screen.dart';
import '../../service/api_service.dart';
import '../../service/session_service.dart';
import '../../theme/app_spacing.dart';
import '../../ui/ui.dart';
import '../../widgets/common_widgets.dart';
import 'shell_widgets.dart';

/// Navegación del Profesor: Hoy · Clases · Justificantes · Avisos · Más.
/// (El profesor NO tiene Citas/Psicología.)
class ProfesorShell extends StatefulWidget {
  const ProfesorShell({super.key, required this.userId, this.nombre});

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
    } catch (e) {
      debugPrint('Error al cargar materias: $e');
      if (mounted) setState(() => _loadingMaterias = false);
    }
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
      onDestinationSelected: (_) => _cargarContador(),
      destinations: [
        RoleDestination(
          icon: Icons.today_outlined,
          selectedIcon: Icons.today,
          label: 'Hoy',
          builder: (_) =>
              _ProfesorHoyTab(userId: widget.userId, nombre: _nombre),
        ),
        RoleDestination(
          icon: Icons.class_outlined,
          selectedIcon: Icons.class_,
          label: 'Clases',
          builder: (_) => _ProfesorClasesTab(
            userId: widget.userId,
            nombre: _nombre,
            materias: _materias,
            loading: _loadingMaterias,
            onRefresh: _cargarMaterias,
          ),
        ),
        RoleDestination(
          icon: Icons.description_outlined,
          selectedIcon: Icons.description,
          label: 'Justificantes',
          builder: (_) => _ProfesorJustificantesTab(
            userId: widget.userId,
            materias: _materias,
            loading: _loadingMaterias,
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

class _ProfesorHoyTab extends StatefulWidget {
  const _ProfesorHoyTab({required this.userId, required this.nombre});

  final String userId;
  final String nombre;

  @override
  State<_ProfesorHoyTab> createState() => _ProfesorHoyTabState();
}

class _ProfesorHoyTabState extends State<_ProfesorHoyTab> {
  final ApiService _api = ApiService();
  bool _loading = true;
  List<Map<String, dynamic>> _clases = [];

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final c = await _api.getClasesHoyProfesor(widget.userId);
      if (!mounted) return;
      setState(() {
        _clases = c;
        _loading = false;
      });
    } catch (e) {
      debugPrint('Error al cargar clases de hoy: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ShellScrollBody(
      onRefresh: _cargar,
      children: [
        ShellWelcomeCard(
          userId: widget.userId,
          nombre: widget.nombre,
          qrLabel: 'QR para iniciar o cerrar clase',
          subtitle:
              'Escanéalo en el lector del salón para iniciar o cerrar tu clase',
        ),
        const SizedBox(height: AppSpacing.md),
        const SectionHeader(title: 'Clases de hoy'),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_clases.isEmpty)
          const StateMessageView(
            icon: Icons.event_available_outlined,
            title: 'No tienes clases programadas hoy',
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < _clases.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  AppListTile(
                    leading: const Icon(Icons.schedule),
                    title: '${_clases[i]['materia_nombre'] ?? 'Clase'}',
                    subtitle:
                        '${_clases[i]['grupo_codigo'] ?? ''} · ${_clases[i]['hora_inicio'] ?? ''}-${_clases[i]['hora_fin'] ?? ''}',
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _ProfesorClasesTab extends StatelessWidget {
  const _ProfesorClasesTab({
    required this.userId,
    required this.nombre,
    required this.materias,
    required this.loading,
    required this.onRefresh,
  });

  final String userId;
  final String nombre;
  final List<Map<String, dynamic>> materias;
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
          for (final m in materias)
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  AppListTile(
                    title: '${m['nombre']}',
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      SessionService().recordActivity();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => GruposScreen(
                            materiaId: m['id'],
                            materiaNombre: m['nombre'],
                          ),
                        ),
                      );
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: AppSpacing.xs,
                        children: [
                          _JustificantesButton(
                            userId: userId,
                            materia: m,
                          ),
                          SecondaryButton(
                            label: 'Avisos',
                            icon: Icons.campaign_outlined,
                            onPressed: () {
                              SessionService().recordActivity();
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => AvisosProfesorScreen(
                                    profesorId: userId,
                                    nombreProfesor: nombre,
                                    materias: materias,
                                    materiaId: m['id']?.toString(),
                                    materiaNombre: m['nombre']?.toString(),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

/// Botón "Justificantes" de una materia con contador de pendientes.
class _JustificantesButton extends StatelessWidget {
  const _JustificantesButton({required this.userId, required this.materia});

  final String userId;
  final Map<String, dynamic> materia;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<int>(
      future: ApiService().getClaseIdAndCount(materia['id']),
      builder: (context, snapshot) {
        final count = snapshot.data ?? 0;
        return SecondaryButton(
          label: count > 0 ? 'Justificantes ($count)' : 'Justificantes',
          icon: Icons.description_outlined,
          onPressed: () {
            SessionService().recordActivity();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => JustificantesProfesorScreen(
                  profesorId: userId,
                  claseId: materia['id'],
                  materiaNombre: materia['nombre'] ?? 'Sin nombre',
                  grupo: '',
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _ProfesorJustificantesTab extends StatelessWidget {
  const _ProfesorJustificantesTab({
    required this.userId,
    required this.materias,
    required this.loading,
  });

  final String userId;
  final List<Map<String, dynamic>> materias;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return ShellScrollBody(
      children: [
        const SectionHeader(
          title: 'Justificantes por materia',
          subtitle:
              'Elige una materia para revisar los justificantes aprobados.',
        ),
        if (materias.isEmpty)
          const StateMessageView(
            icon: Icons.description_outlined,
            title: 'No hay materias asignadas',
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < materias.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  FutureBuilder<int>(
                    future: ApiService().getClaseIdAndCount(materias[i]['id']),
                    builder: (context, snapshot) => AppListTile(
                      leading: const Icon(Icons.description_outlined),
                      title: '${materias[i]['nombre']}',
                      subtitle: (snapshot.data ?? 0) > 0
                          ? '${snapshot.data} por revisar'
                          : null,
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => JustificantesProfesorScreen(
                            profesorId: userId,
                            claseId: materias[i]['id'],
                            materiaNombre:
                                materias[i]['nombre'] ?? 'Sin nombre',
                            grupo: '',
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
