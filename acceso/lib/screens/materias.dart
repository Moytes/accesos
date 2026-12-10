import 'package:flutter/material.dart';
import '../service/api_result.dart';
import '../service/api_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/ui.dart';
import 'asistencias_materias_screen.dart';

/// Materias (clases) de un grupo. Con [soloLectura] (Tutor) la asistencia se
/// abre en modo consulta.
class MateriasScreen extends StatefulWidget {
  final String grupo;

  /// Tutor: la asistencia se abre en solo lectura.
  final bool soloLectura;

  const MateriasScreen({
    Key? key,
    required this.grupo,
    this.soloLectura = false,
  }) : super(key: key);

  @override
  State<MateriasScreen> createState() => _MateriasScreenState();
}

class _MateriasScreenState extends State<MateriasScreen> {
  final ApiService _apiService = ApiService();
  ApiResult<List<Map<String, dynamic>>>? _result; // null = cargando

  @override
  void initState() {
    super.initState();
    _loadMaterias();
  }

  Future<void> _loadMaterias() async {
    if (mounted) setState(() => _result = null);
    final r = await _apiService.getMateriasByGrupoResult(widget.grupo);
    if (!mounted) return;
    setState(() => _result = r);
  }

  @override
  Widget build(BuildContext context) {
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    return SessionWrapper(
      child: Scaffold(
        appBar: AppTopBar(
          title: 'Materias',
          subtitle: 'Grupo ${widget.grupo}',
          actions: [
            AppAction(
              icon: Icons.refresh,
              label: 'Actualizar',
              onPressed: _loadMaterias,
            ),
          ],
        ),
        body: AsyncView<List<Map<String, dynamic>>>(
          result: _result,
          onRetry: _loadMaterias,
          emptyIcon: Icons.menu_book_outlined,
          emptyTitle: 'Este grupo no tiene materias registradas',
          builder: (context, materias) => RefreshIndicator(
            semanticsLabel: 'Actualizar',
            onRefresh: _loadMaterias,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                ContentFrame(
                  child: Column(
                    children: [
                      SectionHeader(
                        title:
                            '${materias.length} ${materias.length == 1 ? 'materia' : 'materias'}',
                        subtitle: widget.soloLectura ? 'Solo consulta' : null,
                      ),
                      for (final m in materias) _tarjeta(context, m, sem),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tarjeta(
    BuildContext context,
    Map<String, dynamic> m,
    AppSemanticColors sem,
  ) {
    final horario = (m['horario'] ?? '').toString();
    final salonHoy = (m['salon_hoy'] ?? '').toString();
    final subtitulo = [
      (m['profesor_nombre'] ?? 'Sin profesor').toString(),
      if (horario.isNotEmpty) horario,
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          AppListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: (m['nombre'] ?? 'Sin nombre').toString(),
            subtitle: subtitulo,
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => AsistenciasMateriasScreen(
                  claseId: '${m['id']}',
                  nombreMateria: (m['nombre'] ?? 'Materia').toString(),
                  grupo: widget.grupo,
                  soloLectura: widget.soloLectura,
                ),
              ),
            ),
          ),
          if (salonHoy.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm),
              child: Row(
                children: [
                  Icon(Icons.meeting_room_outlined, color: sem.retardoAccent),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text('Cambio de aula hoy: $salonHoy',
                        style: Theme.of(context).textTheme.labelLarge),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
