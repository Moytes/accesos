import 'package:flutter/material.dart';
import '../navigation/role_router.dart';
import '../service/api_service.dart';
import '../service/session_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_colors.dart';
import '../widgets/common_widgets.dart';
import '../widgets/lista_asistencia_dialog.dart';
import 'materias.dart';
import 'profile_screen.dart';
import 'noticias_screen.dart';
import 'justificantes_tutor_screen.dart'; // Import agregado

class TutorScreen extends StatefulWidget {
  final String userId;
  final String? nombre;

  const TutorScreen({
    Key? key,
    required this.userId,
    this.nombre,
  }) : super(key: key);

  @override
  State<TutorScreen> createState() => _TutorScreenState();
}

class _TutorScreenState extends State<TutorScreen> {
  final ApiService _apiService = ApiService();
  List<Map<String, dynamic>> _grupos = [];
  bool _isLoading = true;
  bool _fromCache = false;
  bool _isLoggingOut = false;
  String? _errorMessage;
  int _justificantesPendientes = 0; // Contador de justificantes pendientes

  @override
  void initState() {
    super.initState();
    _loadGrupos();
    _cargarContadorJustificantes(); // Cargar contador al iniciar
  }

  Future<void> _loadGrupos() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final r = await _apiService.getGruposByTutorResult(widget.userId);
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      if (r.data != null) {
        _grupos = r.data!;
        _fromCache = r.fromCache;
      } else {
        _errorMessage = r.userMessage;
      }
    });
  }

  /// Elige grupo -> clase del grupo y abre la descarga de la lista oficial (DEV-14).
  Future<void> _descargarListaOficial() async {
    if (_grupos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No tienes grupos asignados.')),
      );
      return;
    }
    Map<String, dynamic>? grupo = _grupos.first;
    if (_grupos.length > 1) {
      grupo = await _elegir<Map<String, dynamic>>(
        titulo: 'Elige el grupo',
        opciones: _grupos,
        etiqueta: (g) => 'Grupo ${g['grupo'] ?? g['codigo'] ?? 'Sin nombre'}',
      );
    }
    if (grupo == null || !mounted) return;
    final nombreGrupo = (grupo['grupo'] ?? grupo['codigo'] ?? '').toString();

    final r = await _apiService.getMateriasByGrupoResult(nombreGrupo);
    if (!mounted) return;
    final clases = r.data;
    if (clases == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(r.userMessage),
          backgroundColor: AppColors.dangerRed,
        ),
      );
      return;
    }
    if (clases.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Este grupo no tiene clases registradas.')),
      );
      return;
    }
    final clase = await _elegir<Map<String, dynamic>>(
      titulo: 'Elige la clase de $nombreGrupo',
      opciones: clases,
      etiqueta: (c) => (c['nombre'] ?? c['materia'] ?? 'Clase').toString(),
    );
    if (clase == null || !mounted) return;
    await mostrarDialogoListaAsistencia(
      context,
      claseId: (clase['id'] ?? clase['clase_id'] ?? '').toString(),
      titulo: '${clase['nombre'] ?? 'Clase'} · $nombreGrupo',
    );
  }

  Future<T?> _elegir<T>({
    required String titulo,
    required List<T> opciones,
    required String Function(T) etiqueta,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                titulo,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: AppColors.primaryDark,
                ),
              ),
            ),
            ...opciones.map(
              (o) => ListTile(
                title: Text(etiqueta(o)),
                onTap: () => Navigator.pop(ctx, o),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _cerrarSesion() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Cerrar sesión?'),
        content: const Text('¿Estás seguro de que deseas cerrar sesión?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    setState(() => _isLoggingOut = true);
    await _apiService.logout(widget.userId);
    await SessionService().endSession();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
  }

  // Método para cargar el contador de justificantes pendientes
  Future<void> _cargarContadorJustificantes() async {
    final count = await _apiService
        .contarJustificantesPendientesTutor(widget.userId);
    if (mounted) setState(() => _justificantesPendientes = count);
  }

  @override
  Widget build(BuildContext context) {
    return SessionWrapper(
      child: Scaffold(
        backgroundColor: const Color(0xFFE8E8E8),
        appBar: AppBar(
          title: const Text(
            'Grupos Tutorados',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          backgroundColor: const Color(0xFF004C8C),
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.white),
          actions: [
            RoleSwitcherButton(
              currentRole: 'tutor',
              userId: widget.userId,
              nombre: widget.nombre,
            ),
            IconButton(
              icon: const Icon(Icons.download, color: Colors.white),
              tooltip: 'Lista oficial de asistencia',
              onPressed: _descargarListaOficial,
            ),
            IconButton(
              icon: const Icon(Icons.newspaper, color: Colors.white),
              tooltip: 'Noticias Institucionales',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const NoticiasFeedScreen(),
                  ),
                );
              },
            ),
            // Botón de justificantes con contador
            Stack(
              children: [
                IconButton(
                  icon: const Icon(Icons.description, color: Colors.white),
                  tooltip: 'Ver justificantes',
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => JustificantesTutorScreen(
                          tutorId: widget.userId,
                          nombreTutor: widget.nombre,
                        ),
                      ),
                    ).then((_) => _cargarContadorJustificantes());
                  },
                ),
                if (_justificantesPendientes > 0)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFF9800),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$_justificantesPendientes',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.account_circle, color: Colors.white),
              tooltip: 'Perfil',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProfileScreen(
                    userId: widget.userId,
                    nombre: widget.nombre,
                  ),
                ),
              ),
            ),
            IconButton(
              icon: _isLoggingOut
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.logout, color: Colors.white),
              tooltip: 'Cerrar sesión',
              onPressed: _isLoggingOut ? null : _cerrarSesion,
            ),
          ],
        ),
        body: Column(
          children: [
            if (_fromCache) const CacheNoticeBar(),
            // Header con información del tutor
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF004C8C),
                    Color(0xFF4A9FD8),
                  ],
                ),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.school,
                    color: Colors.white,
                    size: 50,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    widget.nombre ?? 'Tutor',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFB800),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${_grupos.length} ${_grupos.length == 1 ? 'Grupo' : 'Grupos'}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Lista de grupos
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF004C8C),
                      ),
                    )
                  : _errorMessage != null
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.error_outline,
                                size: 60,
                                color: Colors.red,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                _errorMessage!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton(
                                onPressed: _loadGrupos,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF004C8C),
                                ),
                                child: const Text('Reintentar'),
                              ),
                            ],
                          ),
                        )
                      : _grupos.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.groups_outlined,
                                    size: 80,
                                    color: Colors.grey[400],
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'No tienes grupos asignados',
                                    style: TextStyle(
                                      fontSize: 18,
                                      color: Colors.grey[600],
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  OutlinedButton.icon(
                                    onPressed: _loadGrupos,
                                    icon: const Icon(Icons.refresh),
                                    label: const Text('Reintentar'),
                                  ),
                                ],
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: _loadGrupos,
                              color: const Color(0xFF004C8C),
                              child: ListView.builder(
                                padding: const EdgeInsets.all(16),
                                itemCount: _grupos.length,
                                itemBuilder: (context, index) {
                                  final grupo = _grupos[index];
                                  return _buildGrupoCard(grupo);
                                },
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGrupoCard(Map<String, dynamic> grupo) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 12,
        ),
        leading: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF004C8C).withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(
            Icons.groups,
            color: Color(0xFF004C8C),
            size: 28,
          ),
        ),
        title: Text(
          'Grupo ${grupo['grupo'] ?? 'Sin nombre'}',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF004C8C),
          ),
        ),
        subtitle: Text(
          'Toca para ver materias',
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey[600],
          ),
        ),
        trailing: const Icon(
          Icons.arrow_forward_ios,
          color: Color(0xFF004C8C),
          size: 20,
        ),
        onTap: () {
          // Navegar a la pantalla de materias
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => MateriasScreen(
                grupo: grupo['grupo'] ?? '',
                soloLectura: true, // el tutor solo consulta asistencia
              ),
            ),
          );
        },
      ),
    );
  }
} 