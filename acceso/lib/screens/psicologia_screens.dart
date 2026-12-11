import 'package:flutter/material.dart';
import '../navigation/role_router.dart';
import '../service/api_result.dart';
import '../service/api_service.dart';
import '../service/psicologia_slots.dart';
import '../service/screen_security_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_colors.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/date_format.dart';
import '../ui/ui.dart';
import '../widgets/common_widgets.dart';
import 'noticias_screen.dart';
import 'profile_screen.dart';
import 'psicologia_agendar_screen.dart';
import 'psicologia_widgets.dart';
import 'qralumnos.dart';

export 'psicologia_widgets.dart' show mensajeAgendarCita, mensajeCrearBloque;

/// "jueves 17 de diciembre" (o "Sin fecha" si el backend no la envía).
String _fechaTexto(DateTime? f) => f == null ? 'Sin fecha' : fechaConDia(f);

String _nombrePsicologo(CitaPsicologica c) => c.psicologoNombre ?? 'Psicología';

// ═══════════════════════════════════════════════════════════════════════════
// ALUMNO
// ═══════════════════════════════════════════════════════════════════════════

class CitasAlumnoScreen extends StatefulWidget {
  final String alumnoId;
  final String? nombreAlumno;

  /// Reloj inyectable para pruebas.
  final DateTime Function()? reloj;

  const CitasAlumnoScreen({
    super.key,
    required this.alumnoId,
    this.nombreAlumno,
    this.reloj,
  });

  @override
  State<CitasAlumnoScreen> createState() => _CitasAlumnoScreenState();
}

class _CitasAlumnoScreenState extends State<CitasAlumnoScreen>
    with SingleTickerProviderStateMixin {
  final ApiService _apiService = ApiService();
  late final TabController _tabs;

  ApiResult<List<Map<String, dynamic>>>? _citasR;
  ApiResult<List<Map<String, dynamic>>>? _dispR;
  List<CitaPsicologica> _citas = [];
  List<PsicologoDisponible> _psicologos = [];

  /// Cita recién agendada (id o "fecha|hora") para destacarla en la lista.
  String? _nuevaCitaKey;

  DateTime _ahora() => (widget.reloj ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _cargar();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  /// [silent] conserva lo ya mostrado mientras refresca (pull-to-refresh).
  Future<void> _cargar({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _citasR = null;
        _dispR = null;
      });
    }
    final citasF = _apiService.getCitasAlumnoResult(widget.alumnoId);
    final dispF = _apiService.getDisponibilidadPsicologosResult();
    final citasR = await citasF;
    final dispR = await dispF;
    if (!mounted) return;
    setState(() {
      _citasR = citasR;
      _dispR = dispR;
      _citas = (citasR.data ?? const [])
          .map(CitaPsicologica.fromJson)
          .toList(growable: false);
      _psicologos = agruparPorPsicologo(
        aplanarDisponibilidad(dispR.data ?? const []),
      );
    });
  }

  bool _esNueva(CitaPsicologica c) {
    final k = _nuevaCitaKey;
    if (k == null) return false;
    if (c.id.isNotEmpty && c.id == k) return true;
    return c.fecha != null &&
        '${formatoFechaIso(c.fecha!)}|${minutosAHora(c.inicioMin)}' == k;
  }

  Future<void> _abrirAgendar(PsicologoDisponible p) async {
    final r = await Navigator.of(context).push<AgendarResultado>(
      MaterialPageRoute(
        builder: (_) => AgendarCitaScreen(
          alumnoId: widget.alumnoId,
          psicologo: p,
          citasPropias: _citasR?.data ?? const [],
          reloj: widget.reloj,
        ),
      ),
    );
    if (r == null || !mounted) return;
    _nuevaCitaKey = r.citaId ?? '${r.fecha}|${r.horaInicio}';
    await _cargar(silent: true);
    if (!mounted) return;
    _tabs.animateTo(0);
    context.avisar('Cita agendada con ${p.nombre}.');
  }

  Future<void> _cancelarCita(CitaPsicologica c) async {
    final confirmar = await AppDialog.show<bool>(
      context,
      title: '¿Cancelar esta cita?',
      content: Text(
        'Tu cita con ${_nombrePsicologo(c)} el ${_fechaTexto(c.fecha)} '
        'a las ${minutosAHora(c.inicioMin)} se cancelará y el horario quedará libre.',
      ),
      actions: [
        Builder(
          builder: (ctx) => TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Conservar cita'),
          ),
        ),
        Builder(
          builder: (ctx) => FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sí, cancelar'),
          ),
        ),
      ],
    );
    if (confirmar != true || !mounted) return;
    final r = await _apiService.actualizarEstadoCitaResult(
      citaId: c.id,
      estado: 'cancelada',
      motivoCancelacion: 'Cancelada por el estudiante',
    );
    if (!mounted) return;
    context.avisar(r.isSuccess ? 'Cita cancelada.' : r.userMessage,
        error: !r.isSuccess);
    // 409: la cita cambió de estado en el servidor; refrescar también.
    if (r.isSuccess || r.isConflict) await _cargar(silent: true);
  }

  void _verDetalle(CitaPsicologica c) {
    AppBottomSheet.show<void>(
      context,
      title: 'Detalle de la cita',
      builder: (ctx) => _DetalleCita(
        cita: c,
        puedeCancelar: c.esProxima(_ahora()),
        onCancelar: () {
          Navigator.pop(ctx);
          _cancelarCita(c);
        },
      ),
    );
  }

  Widget _tabMisCitas() {
    return AsyncView<List<Map<String, dynamic>>>(
      result: _citasR,
      onRetry: _cargar,
      emptyIcon: Icons.event_available_outlined,
      emptyTitle: 'Aún no tienes citas',
      emptyMessage:
          'Agenda una cita con un psicólogo en la pestaña "Agendar cita".',
      emptyActionLabel: 'Agendar cita',
      onEmptyAction: () => _tabs.animateTo(1),
      builder: (context, _) {
        final ahora = _ahora();
        final g = agruparCitasAlumno(_citas, ahora: ahora);
        return ListaCentrada(
          onRefresh: () => _cargar(silent: true),
          children: [
            if (g.proxima != null)
              _ProximaCitaCard(
                cita: g.proxima!,
                nueva: _esNueva(g.proxima!),
                onTap: () => _verDetalle(g.proxima!),
                onCancelar: () => _cancelarCita(g.proxima!),
              )
            else
              _SinProximaCard(onAgendar: () => _tabs.animateTo(1)),
            if (g.proximas.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              SectionHeader(
                title: 'Próximas',
                subtitle: g.proximas.length == 1
                    ? '1 cita más agendada'
                    : '${g.proximas.length} citas más agendadas',
              ),
              for (final c in g.proximas)
                _CitaTile(
                  cita: c,
                  nueva: _esNueva(c),
                  onTap: () => _verDetalle(c),
                ),
            ],
            if (g.historial.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              const SectionHeader(
                title: 'Historial',
                subtitle: 'Completadas, canceladas y pasadas',
              ),
              for (final c in g.historial)
                _CitaTile(
                  cita: c,
                  nueva: _esNueva(c),
                  onTap: () => _verDetalle(c),
                ),
            ],
          ],
        );
      },
    );
  }

  Widget _tabAgendar() {
    return AsyncView<List<Map<String, dynamic>>>(
      result: _dispR,
      onRetry: _cargar,
      isEmpty: (_) => _psicologos.isEmpty,
      emptyIcon: Icons.event_busy_outlined,
      emptyTitle: 'No hay horarios de atención publicados',
      emptyMessage: 'Intenta de nuevo más tarde.',
      builder: (context, _) => ListaCentrada(
        onRefresh: () => _cargar(silent: true),
        children: [
          const SectionHeader(
            title: 'Elige a tu psicólogo',
            subtitle: 'Paso 1 de 4 · Revisa sus días y horarios de atención',
          ),
          for (final p in _psicologos)
            _PsicologoCard(psicologo: p, onElegir: () => _abrirAgendar(p)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    return SessionWrapper(
      child: Scaffold(
        backgroundColor: scheme.surfaceContainerLow,
        appBar: AppTopBar(
          title: 'Orientación Psicológica',
          bottom: TabBar(
            controller: _tabs,
            indicatorColor: sem.badge,
            labelColor: scheme.onPrimary,
            unselectedLabelColor: scheme.onPrimary.withValues(alpha: 0.7),
            tabs: const [
              Tab(text: 'Mis citas'),
              Tab(text: 'Agendar cita'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabs,
          children: [_tabMisCitas(), _tabAgendar()],
        ),
      ),
    );
  }
}

/// Tarjeta de un psicólogo con sus días y horarios (paso 1).
class _PsicologoCard extends StatelessWidget {
  const _PsicologoCard({required this.psicologo, required this.onElegir});
  final PsicologoDisponible psicologo;
  final VoidCallback onElegir;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                PsicologoAvatar(nombre: psicologo.nombre, radius: 26),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(psicologo.nombre, style: t.titleMedium),
                      if ((psicologo.correo ?? '').isNotEmpty)
                        Text(
                          psicologo.correo!,
                          style: t.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text('Días y horarios de atención', style: t.labelLarge),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final b in psicologo.bloques)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xxs + 2),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Text(
                      '${nombreDiaSemana(b.diaSemana)} ${b.horaInicio}–${b.horaFin}',
                      style: t.bodyMedium,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            PrimaryButton(
              label: 'Elegir día y hora',
              icon: Icons.event_available,
              expand: true,
              onPressed: onElegir,
            ),
          ],
        ),
      ),
    );
  }
}

/// "Tu próxima cita": tarjeta destacada.
class _ProximaCitaCard extends StatelessWidget {
  const _ProximaCitaCard({
    required this.cita,
    required this.nueva,
    required this.onTap,
    required this.onCancelar,
  });
  final CitaPsicologica cita;
  final bool nueva;
  final VoidCallback onTap;
  final VoidCallback onCancelar;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final fg = scheme.onPrimary;
    return Card(
      color: scheme.primary,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        'Tu próxima cita',
                        style: t.labelLarge
                            ?.copyWith(color: fg.withValues(alpha: 0.85)),
                      ),
                    ),
                  ),
                  if (nueva) const _EtiquetaNueva(),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  PsicologoAvatar(
                      nombre: _nombrePsicologo(cita),
                      radius: 24,
                      invertido: true),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Con',
                            style: t.bodySmall
                                ?.copyWith(color: fg.withValues(alpha: 0.85))),
                        Text(_nombrePsicologo(cita),
                            style: t.titleMedium?.copyWith(color: fg)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              DatoFila(
                icon: Icons.calendar_month_outlined,
                label: 'Fecha',
                value: cita.fecha == null
                    ? 'Sin fecha'
                    : fechaConDiaCap(cita.fecha!),
                color: fg,
              ),
              DatoFila(
                icon: Icons.schedule,
                label: 'Hora',
                value: '${cita.horario} · ${cita.duracionMin} min',
                color: fg,
              ),
              if ((cita.motivo ?? '').isNotEmpty)
                DatoFila(
                  icon: Icons.notes_outlined,
                  label: 'Motivo',
                  value: cita.motivo!,
                  color: fg,
                ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusChip.citaOf(context,
                      CitaEstado.parse(cita.estado) ?? CitaEstado.agendada),
                  OutlinedButton.icon(
                    onPressed: onCancelar,
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Cancelar cita'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: fg,
                      side: BorderSide(color: fg),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EtiquetaNueva extends StatelessWidget {
  const _EtiquetaNueva();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
      decoration: BoxDecoration(
        color: sem.badge,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        'Nueva',
        style: Theme.of(context)
            .textTheme
            .labelSmall
            ?.copyWith(color: scheme.primary, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Aviso cuando el alumno no tiene citas por venir.
class _SinProximaCard extends StatelessWidget {
  const _SinProximaCard({required this.onAgendar});
  final VoidCallback onAgendar;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.event_available_outlined, color: scheme.secondary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text('No tienes citas próximas', style: t.titleMedium),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Agenda una cita con tu psicólogo cuando lo necesites.',
              style: t.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.sm),
            SecondaryButton(
              label: 'Agendar cita',
              icon: Icons.add,
              onPressed: onAgendar,
            ),
          ],
        ),
      ),
    );
  }
}

/// Fila de cita (próximas e historial): psicólogo, fecha, hora y estado.
class _CitaTile extends StatelessWidget {
  const _CitaTile(
      {required this.cita, required this.onTap, this.nueva = false});
  final CitaPsicologica cita;
  final VoidCallback onTap;
  final bool nueva;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final estado = CitaEstado.parse(cita.estado) ?? CitaEstado.agendada;
    final cancelada = estado == CitaEstado.cancelada;
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: nueva
            ? BorderSide(color: scheme.primary, width: 2)
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PsicologoAvatar(nombre: _nombrePsicologo(cita), radius: 20),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Con ${_nombrePsicologo(cita)}',
                            style: t.titleMedium),
                        Text(
                          cita.fecha == null
                              ? 'Sin fecha'
                              : fechaConDiaCap(cita.fecha!),
                          style: t.bodyMedium,
                        ),
                        Text(
                          '${cita.horario} · ${cita.duracionMin} min',
                          style: t.bodyMedium
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusChip.citaOf(context, estado),
                  if (nueva) const _EtiquetaNueva(),
                ],
              ),
              if (cancelada && (cita.motivoCancelacion ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                    'Motivo de cancelación: ${cita.motivoCancelacion}',
                    style:
                        t.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Contenido del detalle de una cita (bottom sheet).
class _DetalleCita extends StatelessWidget {
  const _DetalleCita({
    required this.cita,
    required this.puedeCancelar,
    required this.onCancelar,
  });
  final CitaPsicologica cita;
  final bool puedeCancelar;
  final VoidCallback onCancelar;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final estado = CitaEstado.parse(cita.estado) ?? CitaEstado.agendada;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            PsicologoAvatar(nombre: _nombrePsicologo(cita), radius: 26),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_nombrePsicologo(cita), style: t.titleMedium),
                  if ((cita.psicologoCorreo ?? '').isNotEmpty)
                    Text(
                      cita.psicologoCorreo!,
                      style:
                          t.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Align(
          alignment: Alignment.centerLeft,
          child: StatusChip.citaOf(context, estado),
        ),
        const SizedBox(height: AppSpacing.xs),
        DatoFila(
          icon: Icons.calendar_month_outlined,
          label: 'Fecha',
          value: cita.fecha == null ? 'Sin fecha' : fechaConDiaCap(cita.fecha!),
        ),
        DatoFila(icon: Icons.schedule, label: 'Hora', value: cita.horario),
        DatoFila(
          icon: Icons.timer_outlined,
          label: 'Duración',
          value: '${cita.duracionMin} minutos',
        ),
        if (cita.esSeguimiento)
          const DatoFila(
            icon: Icons.repeat,
            label: 'Tipo',
            value: 'Cita de seguimiento',
          ),
        if ((cita.motivo ?? '').isNotEmpty)
          DatoFila(
              icon: Icons.notes_outlined, label: 'Motivo', value: cita.motivo!),
        if ((cita.motivoCancelacion ?? '').isNotEmpty)
          DatoFila(
            icon: Icons.cancel_outlined,
            label: 'Motivo de cancelación',
            value: cita.motivoCancelacion!,
          ),
        if (puedeCancelar) ...[
          const SizedBox(height: AppSpacing.sm),
          SecondaryButton(
            label: 'Cancelar cita',
            icon: Icons.cancel_outlined,
            expand: true,
            onPressed: onCancelar,
          ),
        ],
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// PSICÓLOGO
// ═══════════════════════════════════════════════════════════════════════════

class PsicologoDashboardScreen extends StatefulWidget {
  final String userId;
  final String? nombre;

  /// Reloj inyectable para pruebas.
  final DateTime Function()? reloj;

  const PsicologoDashboardScreen({
    super.key,
    required this.userId,
    this.nombre,
    this.reloj,
  });

  @override
  State<PsicologoDashboardScreen> createState() =>
      _PsicologoDashboardScreenState();
}

class _PsicologoDashboardScreenState extends State<PsicologoDashboardScreen>
    with SingleTickerProviderStateMixin {
  final ApiService _apiService = ApiService();
  late final TabController _tabs;

  ApiResult<List<Map<String, dynamic>>>? _agendaR;
  ApiResult<List<Map<String, dynamic>>>? _dispR;
  List<CitaPsicologica> _citas = [];
  List<BloqueDisponibilidad> _bloques = [];
  FiltroAgenda _filtro = FiltroAgenda.proximas;
  DateTime? _diaSel;

  DateTime _ahora() => (widget.reloj ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _cargar();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _cargar({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _agendaR = null;
        _dispR = null;
      });
    }
    final agendaF = _apiService.getAgendaPsicologoResult(widget.userId);
    final dispF = _apiService.getDisponibilidadPsicologosResult();
    final agendaR = await agendaF;
    final dispR = await dispF;
    if (!mounted) return;
    setState(() {
      _agendaR = agendaR;
      _dispR = dispR;
      _citas = (agendaR.data ?? const [])
          .map(CitaPsicologica.fromJson)
          .toList(growable: false);
      _bloques = aplanarDisponibilidad(dispR.data ?? const [])
          .where((b) => b.psicologoId == widget.userId)
          .toList();
    });
  }

  Future<void> _cambiarEstado(String citaId, String nuevoEstado) async {
    String? motivo;
    if (nuevoEstado == 'cancelada') {
      // La cancelación del psicólogo exige motivo (si no, 422).
      motivo = await _pedirMotivoCancelacion();
      if (motivo == null || !mounted) return;
    }
    final r = await _apiService.actualizarEstadoCitaResult(
      citaId: citaId,
      estado: nuevoEstado,
      motivoCancelacion: motivo,
    );
    if (!mounted) return;
    final etiqueta = nuevoEstado == 'no_asistio' ? 'no asistió' : nuevoEstado;
    context.avisar(
      r.isSuccess ? 'Cita marcada como $etiqueta.' : r.userMessage,
      error: !r.isSuccess,
    );
    // 409: transición inválida => el estado real cambió; refrescar.
    if (r.isSuccess || r.isConflict) await _cargar(silent: true);
  }

  Future<String?> _pedirMotivoCancelacion() => showDialog<String>(
        context: context,
        builder: (_) => const _MotivoCancelacionDialog(),
      );

  Future<void> _agregarBloqueDisponibilidad() async {
    int dia = 1;
    int inicio = 9 * 60;
    int fin = 13 * 60;
    bool saving = false;
    String? error;

    Future<int?> elegirHora(BuildContext ctx, int actual) async {
      final t = await showTimePicker(
        context: ctx,
        initialTime: TimeOfDay(hour: actual ~/ 60, minute: actual % 60),
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        ),
      );
      return t == null ? null : t.hour * 60 + t.minute;
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AppDialog(
          title: 'Nuevo horario de atención',
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: dia,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Día de la semana',
                ),
                items: [1, 2, 3, 4, 5, 6]
                    .map(
                      (d) => DropdownMenuItem(
                        value: d,
                        child: Text(
                          nombreDiaSemana(d),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: saving
                    ? null
                    : (v) {
                        if (v != null) setDlg(() => dia = v);
                      },
              ),
              const SizedBox(height: AppSpacing.sm),
              SecondaryButton(
                label: 'Inicio: ${minutosAHora(inicio)}',
                icon: Icons.schedule,
                expand: true,
                onPressed: saving
                    ? null
                    : () async {
                        final h = await elegirHora(ctx, inicio);
                        if (h != null) setDlg(() => inicio = h);
                      },
              ),
              const SizedBox(height: AppSpacing.xs),
              SecondaryButton(
                label: 'Fin: ${minutosAHora(fin)}',
                icon: Icons.schedule,
                expand: true,
                onPressed: saving
                    ? null
                    : () async {
                        final h = await elegirHora(ctx, fin);
                        if (h != null) setDlg(() => fin = h);
                      },
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    error!,
                    style: Theme.of(ctx)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: Theme.of(ctx).colorScheme.error),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (fin <= inicio) {
                        setDlg(
                          () => error =
                              'La hora de fin debe ser posterior a la de inicio.',
                        );
                        return;
                      }
                      setDlg(() {
                        saving = true;
                        error = null;
                      });
                      final r =
                          await _apiService.crearDisponibilidadPsicologoResult(
                        psicologoId: widget.userId,
                        diaSemana: dia,
                        horaInicio: minutosAHora(inicio),
                        horaFin: minutosAHora(fin),
                      );
                      if (!ctx.mounted) return;
                      if (r.isSuccess) {
                        Navigator.pop(ctx);
                        await _cargar(silent: true);
                      } else {
                        setDlg(() {
                          saving = false;
                          error = mensajeCrearBloque(r);
                        });
                      }
                    },
              child: Text(saving ? 'Guardando...' : 'Agregar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _eliminarBloque(BloqueDisponibilidad b) async {
    final confirm = await AppDialog.show<bool>(
      context,
      title: 'Eliminar horario',
      content: Text(
        '¿Eliminar ${nombreDiaSemana(b.diaSemana)} ${b.horaInicio} - ${b.horaFin}?',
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
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            child: const Text('Eliminar'),
          ),
        ),
      ],
    );
    if (confirm != true || !mounted) return;
    // Se elimina por el id del BLOQUE de disponibilidad (no el del psicólogo).
    final r = await _apiService.eliminarDisponibilidadPsicologoResult(b.id);
    if (!mounted) return;
    context.avisar(r.isSuccess ? 'Horario eliminado.' : r.userMessage,
        error: !r.isSuccess);
    if (r.isSuccess || r.isNotFound) await _cargar(silent: true);
  }

  void _abrirNota(CitaPsicologica c) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NotaClinicaScreen(
          citaId: c.id,
          alumnoNombre: c.alumnoNombre ?? 'Alumno',
        ),
      ),
    );
  }

  // ─── Agenda por días ───────────────────────────────────────────────────────

  /// Día mostrado: el elegido si sigue disponible; si no, hoy o el siguiente
  /// con citas (o el más reciente).
  DateTime? _elegirDia(List<DateTime> dias, DateTime hoy) {
    if (dias.isEmpty) return null;
    if (_diaSel != null && dias.contains(_diaSel)) return _diaSel;
    if (_filtro == FiltroAgenda.historial) return dias.first;
    return dias.firstWhere((d) => !d.isBefore(hoy), orElse: () => dias.last);
  }

  Widget _tabAgenda() {
    return AsyncView<List<Map<String, dynamic>>>(
      result: _agendaR,
      onRetry: _cargar,
      emptyIcon: Icons.event_note_outlined,
      emptyTitle: 'No hay citas en tu agenda',
      emptyMessage: 'Cuando un alumno agende contigo, aparecerá aquí.',
      builder: (context, _) {
        final scheme = Theme.of(context).colorScheme;
        final ahora = _ahora();
        final hoy = DateTime(ahora.year, ahora.month, ahora.day);
        final filtradas = filtrarAgenda(_citas, _filtro, ahora: ahora);
        final porDia = agruparCitasPorDia(filtradas);
        final dias = porDia.keys.toList()
          ..sort((a, b) => _filtro == FiltroAgenda.historial
              ? b.compareTo(a)
              : a.compareTo(b));
        final sel = _elegirDia(dias, hoy);
        return ListaCentrada(
          onRefresh: () => _cargar(silent: true),
          children: [
            KpiGrid(
              children: [
                KpiCard(
                  label: 'Citas hoy',
                  value: '${citasActivasEnDia(_citas, hoy)}',
                  icon: Icons.today_outlined,
                ),
                KpiCard(
                  label: 'Esta semana',
                  value: '${citasActivasEnSemana(_citas, hoy)}',
                  icon: Icons.date_range_outlined,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final (f, label) in const [
                  (FiltroAgenda.proximas, 'Próximas'),
                  (FiltroAgenda.todas, 'Todas'),
                  (FiltroAgenda.historial, 'Historial'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _filtro == f,
                    showCheckmark: false,
                    selectedColor: scheme.primary,
                    labelStyle: Theme.of(context)
                        .textTheme
                        .labelLarge
                        ?.copyWith(
                          color:
                              _filtro == f ? scheme.onPrimary : scheme.primary,
                        ),
                    onSelected: (_) => setState(() {
                      _filtro = f;
                      _diaSel = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (sel == null)
              _SinCitasFiltro(filtro: _filtro)
            else ...[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final d in dias) ...[
                      _DiaAgendaItem(
                        fecha: d,
                        ahora: ahora,
                        total: porDia[d]!.length,
                        seleccionado: d == sel,
                        onTap: () => setState(() => _diaSel = d),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SectionHeader(
                title: encabezadoDia(sel, ahora),
                subtitle: porDia[sel]!.length == 1
                    ? '1 cita'
                    : '${porDia[sel]!.length} citas',
              ),
              for (final c in porDia[sel]!)
                _CitaAgendaCard(
                  cita: c,
                  onNota: () => _abrirNota(c),
                  onEstado: (v) => _cambiarEstado(c.id, v),
                ),
            ],
            const SizedBox(height: 72),
          ],
        );
      },
    );
  }

  Widget _tabDisponibilidad() {
    return AsyncView<List<Map<String, dynamic>>>(
      result: _dispR,
      onRetry: _cargar,
      isEmpty: (_) => _bloques.isEmpty,
      emptyIcon: Icons.schedule_outlined,
      emptyTitle: 'Aún no publicas horarios de atención',
      emptyMessage: 'Usa el botón + para agregar un bloque.',
      builder: (context, _) {
        final scheme = Theme.of(context).colorScheme;
        return ListaCentrada(
          onRefresh: () => _cargar(silent: true),
          children: [
            const SectionHeader(
              title: 'Tus horarios de atención',
              subtitle: 'Los alumnos agendan dentro de estos bloques.',
            ),
            for (final b in _bloques)
              Card(
                margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: AppListTile(
                  leading: Icon(Icons.schedule, color: scheme.primary),
                  title: nombreDiaSemana(b.diaSemana),
                  subtitle: '${b.horaInicio} – ${b.horaFin}',
                  trailing: IconButton(
                    tooltip: 'Eliminar horario',
                    icon: Icon(Icons.delete_outline, color: scheme.error),
                    onPressed: () => _eliminarBloque(b),
                  ),
                ),
              ),
            const SizedBox(height: 72),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    return SessionWrapper(
      child: Scaffold(
        backgroundColor: scheme.surfaceContainerLow,
        appBar: AppTopBar(
          title: 'CONTROL+ · Psicología',
          trailing: [
            RoleSwitcherButton(
              currentRole: 'psicologo',
              userId: widget.userId,
              nombre: widget.nombre,
            ),
          ],
          actions: [
            AppAction(
              icon: Icons.newspaper,
              label: 'Noticias',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NoticiasFeedScreen()),
              ),
            ),
            AppAction(
              icon: Icons.qr_code_2,
              label: 'Mi QR',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => QRScreen(userId: widget.userId),
                ),
              ),
            ),
            AppAction(
              icon: Icons.person_outline,
              label: 'Mi Perfil',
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
          ],
          bottom: TabBar(
            controller: _tabs,
            indicatorColor: sem.badge,
            labelColor: scheme.onPrimary,
            unselectedLabelColor: scheme.onPrimary.withValues(alpha: 0.7),
            tabs: const [
              Tab(text: 'Agenda'),
              Tab(text: 'Disponibilidad'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton(
          tooltip: 'Agregar horario de atención',
          onPressed: _agregarBloqueDisponibilidad,
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          child: const Icon(Icons.add_alarm),
        ),
        body: TabBarView(
          controller: _tabs,
          children: [_tabAgenda(), _tabDisponibilidad()],
        ),
      ),
    );
  }
}

/// Pide el motivo de la cancelación (obligatorio para el psicólogo). Es un
/// widget propio para que el controlador se libere junto con el diálogo (no
/// durante su animación de salida).
class _MotivoCancelacionDialog extends StatefulWidget {
  const _MotivoCancelacionDialog();

  @override
  State<_MotivoCancelacionDialog> createState() =>
      _MotivoCancelacionDialogState();
}

class _MotivoCancelacionDialogState extends State<_MotivoCancelacionDialog> {
  final TextEditingController _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppDialog(
      title: 'Cancelar cita',
      content: AppTextField(
        label: 'Motivo de la cancelación (obligatorio)',
        controller: _ctrl,
        maxLines: 3,
        errorText: _error,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Volver'),
        ),
        FilledButton(
          onPressed: () {
            if (_ctrl.text.trim().isEmpty) {
              setState(() => _error = 'Escribe el motivo.');
              return;
            }
            Navigator.pop(context, _ctrl.text.trim());
          },
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          child: const Text('Cancelar cita'),
        ),
      ],
    );
  }
}

class _SinCitasFiltro extends StatelessWidget {
  const _SinCitasFiltro({required this.filtro});
  final FiltroAgenda filtro;

  @override
  Widget build(BuildContext context) {
    final texto = switch (filtro) {
      FiltroAgenda.proximas => 'No tienes citas próximas.',
      FiltroAgenda.historial => 'Aún no hay citas en el historial.',
      FiltroAgenda.todas => 'No hay citas registradas.',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Icon(Icons.event_busy_outlined,
                color: Theme.of(context).colorScheme.secondary),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(texto, style: Theme.of(context).textTheme.bodyLarge),
            ),
          ],
        ),
      ),
    );
  }
}

/// Día de la tira de la agenda con el contador de citas.
class _DiaAgendaItem extends StatelessWidget {
  const _DiaAgendaItem({
    required this.fecha,
    required this.ahora,
    required this.total,
    required this.seleccionado,
    required this.onTap,
  });
  final DateTime fecha;
  final DateTime ahora;
  final int total;
  final bool seleccionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final fg = seleccionado ? scheme.onPrimary : scheme.primary;
    final conteo = total == 1 ? '1 cita' : '$total citas';
    return Semantics(
      button: true,
      selected: seleccionado,
      label: '${fechaConDiaCap(fecha)}, $conteo',
      excludeSemantics: true,
      child: Material(
        color: seleccionado ? scheme.primary : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(
              color: seleccionado ? scheme.primary : scheme.outlineVariant),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 72, minHeight: 88),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(etiquetaRelativa(fecha, ahora) ?? diaCorto(fecha),
                      style: t.labelLarge?.copyWith(color: fg)),
                  Text('${fecha.day}',
                      style: t.titleLarge
                          ?.copyWith(color: fg, fontWeight: FontWeight.w700)),
                  Text(mesCorto(fecha),
                      style: t.bodySmall?.copyWith(color: fg)),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(conteo,
                      style: t.labelSmall?.copyWith(color: fg),
                      textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cita en la agenda del psicólogo: SOLO hora, nombre y matrícula del alumno y
/// estado (el motivo y el grupo no se muestran: son confidenciales).
class _CitaAgendaCard extends StatelessWidget {
  const _CitaAgendaCard({
    required this.cita,
    required this.onNota,
    required this.onEstado,
  });
  final CitaPsicologica cita;
  final VoidCallback onNota;
  final ValueChanged<String> onEstado;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final estado = CitaEstado.parse(cita.estado) ?? CitaEstado.agendada;
    final matricula = cita.alumnoMatricula;
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.schedule, size: 20, color: scheme.secondary),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    cita.horario,
                    style: t.titleMedium?.copyWith(color: scheme.primary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(cita.alumnoNombre ?? 'Alumno', style: t.bodyLarge),
            Text(
              matricula == null
                  ? 'Matrícula: sin registro'
                  : 'Matrícula: $matricula',
              style: t.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusChip.citaOf(context, estado),
                FilledButton.icon(
                  onPressed: onNota,
                  icon: const Icon(Icons.lock_outline, size: 18),
                  label: const Text('Nota clínica'),
                ),
                // Solo una cita agendada admite transición de estado (si no, 409).
                if (cita.agendada)
                  PopupMenuButton<String>(
                    tooltip: 'Cambiar estado de la cita',
                    onSelected: onEstado,
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'completada',
                        child: Text('Marcar completada'),
                      ),
                      PopupMenuItem(
                        value: 'no_asistio',
                        child: Text('No asistió'),
                      ),
                      PopupMenuItem(
                        value: 'cancelada',
                        child: Text('Cancelar cita'),
                      ),
                    ],
                    child: Container(
                      constraints: const BoxConstraints(
                          minHeight: AppLayout.minTouchTarget),
                      padding:
                          const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: scheme.outline),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.edit_outlined,
                              size: 18, color: scheme.primary),
                          const SizedBox(width: AppSpacing.xs),
                          Text('Cambiar estado',
                              style: t.labelLarge
                                  ?.copyWith(color: scheme.primary)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Expediente clínico confidencial protegido con ScreenSecurityService y cero caché local.
class NotaClinicaScreen extends StatefulWidget {
  final String citaId;
  final String alumnoNombre;

  const NotaClinicaScreen({
    super.key,
    required this.citaId,
    required this.alumnoNombre,
  });

  @override
  State<NotaClinicaScreen> createState() => _NotaClinicaScreenState();
}

class _NotaClinicaScreenState extends State<NotaClinicaScreen> {
  final ApiService _apiService = ApiService();
  final ScreenSecurityService _security = ScreenSecurityService();

  final TextEditingController _notasCtrl = TextEditingController();
  final TextEditingController _acuerdosCtrl = TextEditingController();
  String _nivelRiesgo = 'bajo';
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorCarga;

  @override
  void initState() {
    super.initState();
    _security.acquire();
    _cargarNota();
  }

  @override
  void dispose() {
    _notasCtrl.dispose();
    _acuerdosCtrl.dispose();
    _security.release();
    super.dispose();
  }

  Future<void> _cargarNota() async {
    setState(() {
      _isLoading = true;
      _errorCarga = null;
    });
    final r = await _apiService.getNotaClinicaResult(widget.citaId);
    if (!mounted) return;
    final res = r.data;
    if (res != null) {
      _notasCtrl.text =
          (res['notas_clinicas'] ?? res['notasClinicas'] ?? '').toString();
      _acuerdosCtrl.text =
          (res['acuerdos_seguimiento'] ?? res['acuerdosSeguimiento'] ?? '')
              .toString();
      final nr =
          (res['nivel_riesgo'] ?? res['nivelRiesgo'] ?? 'bajo').toString();
      if (['bajo', 'medio', 'alto'].contains(nr)) _nivelRiesgo = nr;
    } else if (!r.isNotFound) {
      // 404 = todavía no hay nota (formulario vacío). Cualquier otro fallo es error
      // (p. ej. 403: solo el psicólogo de la cita accede al expediente).
      _errorCarga = r.userMessage;
    }
    setState(() => _isLoading = false);
  }

  Future<void> _guardar() async {
    if (_notasCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa las notas clínicas.')),
      );
      return;
    }
    setState(() => _isSaving = true);
    final r = await _apiService.upsertNotaClinicaResult(
      citaId: widget.citaId,
      notasClinicas: _notasCtrl.text.trim(),
      acuerdosSeguimiento: _acuerdosCtrl.text.trim(),
      nivelRiesgo: _nivelRiesgo,
    );
    if (!mounted) return;
    setState(() => _isSaving = false);

    if (r.isSuccess) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nota clínica guardada de forma segura.'),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(r.userMessage),
          backgroundColor: AppColors.dangerRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SessionWrapper(
      child: Scaffold(
        backgroundColor: AppColors.surfaceLight,
        appBar: AppBar(
          backgroundColor: AppColors.primaryDark,
          foregroundColor: Colors.white,
          title: const Text('Expediente Confidencial'),
        ),
        body: ValueListenableBuilder<bool>(
          valueListenable: _security.isCaptured,
          builder: (context, captured, _) {
            if (captured) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.security,
                        size: 56,
                        color: AppColors.warning,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Grabación o captura detectada.\nEl expediente confidencial fue ocultado por seguridad.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              );
            }
            if (_isLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (_errorCarga != null) {
              return StateMessageView(
                icon: Icons.lock_outline,
                title: 'No se pudo abrir el expediente',
                message: _errorCarga,
                isError: true,
                onRetry: _cargarNota,
              );
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSoftBlue,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.verified_user,
                        color: AppColors.primaryDark,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Paciente: ${widget.alumnoNombre} · Bloqueo de captura activo (no se almacena localmente).',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  value: _nivelRiesgo,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Nivel de riesgo',
                    border: OutlineInputBorder(),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'bajo', child: Text('Bajo')),
                    DropdownMenuItem(value: 'medio', child: Text('Medio')),
                    DropdownMenuItem(value: 'alto', child: Text('Alto')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _nivelRiesgo = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _notasCtrl,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: 'Notas clínicas de sesión',
                    border: OutlineInputBorder(),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _acuerdosCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Acuerdos y plan de seguimiento',
                    border: OutlineInputBorder(),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isSaving ? null : _guardar,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(
                      _isSaving ? 'Guardando...' : 'Guardar Nota Clínica',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryDark,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
