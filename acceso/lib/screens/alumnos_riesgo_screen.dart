import 'package:flutter/material.dart';
import '../models/alumno_riesgo.dart';
import '../service/api_result.dart';
import '../service/api_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_spacing.dart';
import '../ui/ui.dart';
import 'ficha_alumno_lectura_screen.dart';

/// Abre la ficha de solo lectura del alumno (materia más crítica).
void abrirFichaAlumnoEnRiesgo(BuildContext context, AlumnoEnRiesgo a) {
  final claseId = a.claseIdPrincipal;
  if (claseId == null || claseId.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Este alumno no tiene materias asociadas.')),
    );
    return;
  }
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => FichaAlumnoLecturaScreen(
        alumnoId: a.id,
        alumnoNombre: a.nombre,
        claseId: claseId,
        materiaNombre: a.materiaPrincipal,
        matricula: a.matricula,
      ),
    ),
  );
}

/// Fila de un alumno en riesgo: nombre, grupo/materia, % y nivel (ícono + texto).
class AlumnoRiesgoTile extends StatelessWidget {
  const AlumnoRiesgoTile({super.key, required this.alumno, this.onTap});

  final AlumnoEnRiesgo alumno;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final pct = alumno.porcentajeGlobal;
    final nivel = NivelAsistencia.fromPorcentaje(pct);
    final pctTexto = '${pct.toStringAsFixed(pct % 1 == 0 ? 0 : 1)} %';
    final materia = alumno.materiaPrincipal;
    return Semantics(
      container: true,
      button: onTap != null,
      label:
          '${alumno.nombre}, grupo ${alumno.grupo}, asistencia $pctTexto, ${nivel == NivelAsistencia.riesgo ? 'en riesgo' : 'atención'}',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppListTile.minHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md, vertical: AppSpacing.xs),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: scheme.primaryContainer,
                    foregroundColor: scheme.onPrimaryContainer,
                    child: Text(alumno.nombre.isEmpty
                        ? '?'
                        : alumno.nombre[0].toUpperCase()),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(alumno.nombre,
                            style: t.bodyLarge,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis),
                        Text(
                          materia == null
                              ? 'Grupo ${alumno.grupo}'
                              : 'Grupo ${alumno.grupo} · $materia',
                          style: t.bodyMedium
                              ?.copyWith(color: scheme.onSurfaceVariant),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xxs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(pctTexto,
                                style: t.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.bold)),
                            StatusChip.nivelOf(context, nivel),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lista completa de alumnos en riesgo con filtro por grupo (solo lectura).
class AlumnosRiesgoScreen extends StatefulWidget {
  const AlumnosRiesgoScreen(
      {super.key, required this.tutorId, this.umbral = 80});

  final String tutorId;
  final int umbral;

  @override
  State<AlumnosRiesgoScreen> createState() => _AlumnosRiesgoScreenState();
}

class _AlumnosRiesgoScreenState extends State<AlumnosRiesgoScreen> {
  final ApiService _api = ApiService();
  ApiResult<List<AlumnoEnRiesgo>>? _result; // null = cargando
  String? _grupo; // null = todos

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    if (mounted) setState(() => _result = null);
    final r = await _api.getAlertasFaltasTutorResult(widget.tutorId,
        umbral: widget.umbral);
    if (mounted) setState(() => _result = r);
  }

  @override
  Widget build(BuildContext context) {
    return SessionWrapper(
      child: Scaffold(
        appBar: AppTopBar(
          title: 'Alumnos en riesgo',
          subtitle: 'Asistencia menor a ${widget.umbral} %',
          actions: [
            AppAction(
                icon: Icons.refresh, label: 'Actualizar', onPressed: _cargar),
          ],
        ),
        body: AsyncView<List<AlumnoEnRiesgo>>(
          result: _result,
          onRetry: _cargar,
          emptyIcon: Icons.verified_outlined,
          emptyTitle: 'Sin alumnos en riesgo',
          emptyMessage:
              'Todos tus alumnos tienen ${widget.umbral} % de asistencia o más.',
          builder: (context, todos) => _lista(context, todos),
        ),
      ),
    );
  }

  Widget _lista(BuildContext context, List<AlumnoEnRiesgo> todos) {
    final grupos = {for (final a in todos) a.grupo}.toList()..sort();
    final seleccionado = grupos.contains(_grupo) ? _grupo : null;
    final items = seleccionado == null
        ? todos
        : todos.where((a) => a.grupo == seleccionado).toList();
    return RefreshIndicator(
      semanticsLabel: 'Actualizar',
      onRefresh: _cargar,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          ContentFrame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (grupos.length > 1) ...[
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      ChoiceChip(
                        label: const Text('Todos'),
                        selected: seleccionado == null,
                        onSelected: (_) => setState(() => _grupo = null),
                      ),
                      for (final g in grupos)
                        ChoiceChip(
                          label: Text(g),
                          selected: seleccionado == g,
                          onSelected: (_) => setState(() => _grupo = g),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                Text(
                  '${items.length} ${items.length == 1 ? 'alumno' : 'alumnos'}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var i = 0; i < items.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        AlumnoRiesgoTile(
                          alumno: items[i],
                          onTap: () =>
                              abrirFichaAlumnoEnRiesgo(context, items[i]),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
