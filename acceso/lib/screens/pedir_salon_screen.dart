import 'package:flutter/material.dart';
import '../service/api_service.dart';
import '../service/connectivity_service.dart';
import '../service/session_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_colors.dart';
import '../service/api_result.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/ui.dart';
import 'qralumnos.dart';

class PedirSalonScreen extends StatefulWidget {
  final String profesorId;
  final String nombreProfesor;
  final String? numeroEmpleado;

  const PedirSalonScreen({
    super.key,
    required this.profesorId,
    required this.nombreProfesor,
    this.numeroEmpleado,
  });

  @override
  State<PedirSalonScreen> createState() => _PedirSalonScreenState();
}

class _PedirSalonScreenState extends State<PedirSalonScreen> {
  final ApiService _apiService = ApiService();
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _numEmpCtrl;
  final TextEditingController _materiaCtrl = TextEditingController();
  final TextEditingController _motivoCtrl = TextEditingController();

  List<Map<String, dynamic>> _salones = [];
  List<Map<String, dynamic>> _misReservaciones = [];
  List<Map<String, dynamic>> _clasesProfesor = [];
  List<Map<String, dynamic>> _clasesHoy = [];

  String? _salonSeleccionadoId;
  String? _claseSeleccionadaId;
  String _tipoUso = 'asesoria';
  int _duracionMinutos = 120;
  bool _requierePaseLista = false;

  bool _isLoading = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _numEmpCtrl = TextEditingController(
      text: widget.numeroEmpleado ?? SessionService().numeroEmpleado ?? '',
    );
    _cargarDatos();
  }

  @override
  void dispose() {
    _numEmpCtrl.dispose();
    _materiaCtrl.dispose();
    _motivoCtrl.dispose();
    super.dispose();
  }

  bool _salonEstaDisponible(Map<String, dynamic> s) =>
      s['disponible'] == true || s['ocupado'] == false;

  Future<void> _cargarDatos() async {
    setState(() => _isLoading = true);
    final results = await Future.wait([
      _apiService.getSalonesConEstado(),
      _apiService.getReservacionesActivasProfesor(widget.profesorId),
      _apiService.getMateriasByProfesor(widget.profesorId),
      _apiService.getClasesHoyProfesor(widget.profesorId),
    ]);

    if (!mounted) return;
    final salones = results[0];
    final disponibles = salones.where(_salonEstaDisponible).toList();

    setState(() {
      _salones = salones;
      _misReservaciones = results[1];
      _clasesProfesor = results[2];
      _clasesHoy = results[3];
      if (_salonSeleccionadoId == null && disponibles.isNotEmpty) {
        _salonSeleccionadoId = disponibles.first['id']?.toString();
      }
      _isLoading = false;
    });
  }

  Future<void> _reubicarClaseSheet(Map<String, dynamic> claseHoy) async {
    final horarioId = (claseHoy['clase_horario_id'] ?? '').toString();
    if (horarioId.isEmpty) return;

    final desde = DateTime.tryParse('${claseHoy['fecha_inicio_utc'] ?? ''}');
    final hasta = DateTime.tryParse('${claseHoy['fecha_fin_utc'] ?? ''}');
    final libres = await _apiService.getSalonesEstadoRango(
      desde: desde,
      hasta: hasta,
      soloLibres: true,
    );
    if (!mounted) return;

    final candidatoSalones = libres.isNotEmpty
        ? libres
        : _salones.where(_salonEstaDisponible).toList();
    if (candidatoSalones.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('No hay salones libres disponibles en ese horario hoy.'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    String nuevoSalonId = candidatoSalones.first['id'].toString();
    final motivoCtrl = TextEditingController(
      text: claseHoy['salon_fijo_ocupado_evento'] == true
          ? 'Salón habitual ocupado por evento institucional'
          : 'Cambio temporal de aula por hoy',
    );

    final ok = await AppBottomSheet.show<bool>(
      context,
      title: 'Cambiar aula por hoy',
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${claseHoy['materia_nombre'] ?? ''} · ${claseHoy['grupo_codigo'] ?? ''} (${claseHoy['hora_inicio']}-${claseHoy['hora_fin']})',
              style: Theme.of(ctx).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              value: nuevoSalonId,
              isExpanded: true,
              decoration: const InputDecoration(
                  labelText: 'Salón libre disponible hoy'),
              items: candidatoSalones.map((s) {
                final num = (s['numero'] ?? '').toString();
                final nom = (s['nombre'] ?? '').toString();
                final edif = (s['edificio'] ?? '').toString();
                return DropdownMenuItem(
                  value: s['id'].toString(),
                  child: Text(
                    '$num${nom.isNotEmpty ? " · $nom" : ""}${edif.isNotEmpty ? " ($edif)" : ""}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList(),
              onChanged: (v) {
                if (v != null) setSheet(() => nuevoSalonId = v);
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              label: 'Motivo del cambio (visible para el grupo)',
              controller: motivoCtrl,
            ),
            const SizedBox(height: AppSpacing.md),
            PrimaryButton(
              label: 'Confirmar cambio solo hoy',
              icon: Icons.swap_horiz_rounded,
              expand: true,
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      ),
    );

    if (ok != true || !mounted) return;
    final res = await _apiService.reubicarClaseSalon(
      claseHorarioId: horarioId,
      nuevoSalonId: nuevoSalonId,
      motivo: motivoCtrl.text.trim(),
    );
    if (!mounted) return;
    final exito = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          exito
              ? 'Aula reubicada por hoy. Tu salón habitual quedó libre para hoy.'
              : (res['message']?.toString() ?? 'No se pudo reubicar.'),
        ),
        backgroundColor: exito ? AppColors.success : AppColors.dangerRed,
      ),
    );
    if (exito) await _cargarDatos();
  }

  Future<void> _reservar() async {
    if (!_formKey.currentState!.validate()) return;
    if (_salonSeleccionadoId == null || _salonSeleccionadoId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecciona un salón disponible.'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    if (!ConnectivityService().isOnline.value) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Se requiere conexión a internet para reservar un salón.'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final res = await _apiService.reservarSalon(
      salonId: _salonSeleccionadoId!,
      profesorId: widget.profesorId,
      numeroEmpleado: _numEmpCtrl.text.trim(),
      nombreProfesor: widget.nombreProfesor,
      materia: _materiaCtrl.text.trim(),
      motivo: _motivoCtrl.text.trim(),
      claseId: _claseSeleccionadaId,
      tipoUso: _tipoUso,
      duracionMinutos: _duracionMinutos,
      requierePaseLista: _requierePaseLista,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (res['success'] == true || res['id'] != null) {
      _materiaCtrl.clear();
      _motivoCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Salón reservado correctamente.'),
          backgroundColor: AppColors.success,
        ),
      );
      await _cargarDatos();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ??
                _apiService.lastError ??
                'No se pudo reservar el salón.',
          ),
          backgroundColor: AppColors.dangerRed,
        ),
      );
    }
  }

  Future<void> _checkIn(String reservacionId) async {
    final ok = await _apiService.checkInSalon(reservacionId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Check-in registrado correctamente.'
              : (_apiService.lastError ?? 'No se pudo realizar check-in.'),
        ),
        backgroundColor: ok ? AppColors.success : AppColors.dangerRed,
      ),
    );
    if (ok) await _cargarDatos();
  }

  Future<void> _liberar(String reservacionId) async {
    final ok = await _apiService.liberarSalon(reservacionId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Salón liberado.'
              : (_apiService.lastError ?? 'No se pudo liberar.'),
        ),
        backgroundColor: ok ? AppColors.success : AppColors.dangerRed,
      ),
    );
    if (ok) await _cargarDatos();
  }

  Future<void> _cancelar(String reservacionId) async {
    final ok = await _apiService.cancelarReservacionSalon(reservacionId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Reservación cancelada.'
              : (_apiService.lastError ?? 'No se pudo cancelar.'),
        ),
        backgroundColor: ok ? AppColors.success : AppColors.dangerRed,
      ),
    );
    if (ok) await _cargarDatos();
  }

  @override
  Widget build(BuildContext context) {
    final libres = _salones.where(_salonEstaDisponible).toList();

    return SessionWrapper(
      child: Scaffold(
        appBar: AppTopBar(
          title: 'Solicitar salón',
          actions: [
            AppAction(
              icon: Icons.refresh,
              label: 'Actualizar',
              onPressed: _cargarDatos,
            ),
          ],
        ),
        body: AsyncView<List<Map<String, dynamic>>>(
          result: _isLoading ? null : ApiResult.success(_salones),
          onRetry: _cargarDatos,
          isEmpty: (_) => false,
          builder: (context, _) => RefreshIndicator(
            semanticsLabel: 'Actualizar',
            onRefresh: _cargarDatos,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                ContentFrame(
                  form: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_clasesHoy.isNotEmpty) ...[
                        const SectionHeader(
                            title: 'Mis clases de hoy (cambio de aula)'),
                        for (final ch in _clasesHoy) _claseHoyCard(ch),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      if (_misReservaciones.isNotEmpty) ...[
                        const SectionHeader(title: 'Mis reservaciones activas'),
                        for (final r in _misReservaciones)
                          _buildReservacionCard(r),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      _formulario(libres),
                      const SizedBox(height: AppSpacing.md),
                      SectionHeader(
                        title:
                            'Disponibilidad general (${libres.length}/${_salones.length} libres)',
                      ),
                      _disponibilidad(),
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

  Widget _claseHoyCard(Map<String, dynamic> ch) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    final reubicado = ch['reubicado_hoy'] == true;
    final conflicto = ch['salon_fijo_ocupado_evento'] == true;
    final salonFijo =
        '${ch['salon_fijo_numero'] ?? ''} ${(ch['salon_fijo_nombre'] ?? '').toString()}'
            .trim();
    final salonHoy =
        '${ch['salon_hoy_numero'] ?? ''} ${(ch['salon_hoy_nombre'] ?? '').toString()}'
            .trim();
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${ch['materia_nombre'] ?? ''} (${ch['grupo_codigo'] ?? ''})',
              style: t.titleMedium?.copyWith(color: scheme.primary),
            ),
            Text('${ch['hora_inicio']}-${ch['hora_fin']}', style: t.bodyMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              reubicado
                  ? 'Reubicada hoy a: $salonHoy (habitual: $salonFijo)'
                  : 'Aula habitual: ${salonFijo.isNotEmpty ? salonFijo : "Sin aula"}',
              style: t.bodyMedium,
            ),
            if (reubicado || conflicto) ...[
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  if (reubicado)
                    StatusChip.custom(
                      label: 'Reubicada hoy',
                      icon: Icons.swap_horiz_rounded,
                      accent: sem.pendiente,
                      textColor: sem.onStatusText,
                    ),
                  if (conflicto && !reubicado)
                    StatusChip.custom(
                      label:
                          'Aula habitual solicitada (${ch['evento_motivo'] ?? 'evento'})',
                      icon: Icons.warning_amber_rounded,
                      accent: sem.faltaAccent,
                      textColor: sem.onStatusText,
                    ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.xs),
            Align(
              alignment: Alignment.centerRight,
              child: SecondaryButton(
                label:
                    reubicado ? 'Cambiar a otra aula' : 'Cambiar aula por hoy',
                icon: Icons.swap_horiz_rounded,
                onPressed: () => _reubicarClaseSheet(ch),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _formulario(List<Map<String, dynamic>> libres) {
    final t = Theme.of(context).textTheme;
    final tipoUso = DropdownButtonFormField<String>(
      value: _tipoUso,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Tipo de uso'),
      items: const [
        DropdownMenuItem(value: 'asesoria', child: Text('Asesoría')),
        DropdownMenuItem(
            value: 'clase_extra', child: Text('Clase extra / Reposición')),
        DropdownMenuItem(
            value: 'tutoria_grupal', child: Text('Tutoría grupal')),
        DropdownMenuItem(
            value: 'tutoria_individual', child: Text('Tutoría individual')),
        DropdownMenuItem(value: 'evento', child: Text('Evento')),
      ],
      onChanged: (v) {
        if (v != null) setState(() => _tipoUso = v);
      },
    );
    final duracion = DropdownButtonFormField<int>(
      value: _duracionMinutos,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Duración'),
      items: [
        for (final m in const [60, 90, 120, 180])
          DropdownMenuItem(value: m, child: Text('$m min')),
      ],
      onChanged: (v) {
        if (v != null) setState(() => _duracionMinutos = v);
      },
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text('Nueva solicitud de salón', style: t.titleMedium),
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String>(
                isExpanded: true,
                value: libres.any(
                  (s) => s['id']?.toString() == _salonSeleccionadoId,
                )
                    ? _salonSeleccionadoId
                    : null,
                decoration:
                    const InputDecoration(labelText: 'Salón disponible'),
                items: libres.map((s) {
                  final id = s['id'].toString();
                  final num = s['numero'] ?? '';
                  final nom = s['nombre'] ?? '';
                  final edif = s['edificio'] ?? '';
                  return DropdownMenuItem(
                    value: id,
                    child: Text(
                      '$num ${nom.toString().isNotEmpty ? "· $nom" : ""} ${edif.toString().isNotEmpty ? "($edif)" : ""}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (v) => setState(() => _salonSeleccionadoId = v),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                label: 'Número de empleado',
                controller: _numEmpCtrl,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Ingresa tu número de empleado'
                    : null,
              ),
              const SizedBox(height: AppSpacing.sm),
              LayoutBuilder(builder: (context, c) {
                if (c.maxWidth >= 440) {
                  return Row(
                    children: [
                      Expanded(child: tipoUso),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(child: duracion),
                    ],
                  );
                }
                return Column(children: [
                  tipoUso,
                  const SizedBox(height: AppSpacing.sm),
                  duracion,
                ]);
              }),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                label: 'Materia o actividad',
                controller: _materiaCtrl,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Indica la materia o actividad'
                    : null,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                label: 'Motivo de solicitud',
                controller: _motivoCtrl,
                maxLines: 2,
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Indica el motivo' : null,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Requiere pase de lista con QR'),
                value: _requierePaseLista,
                onChanged: (v) => setState(() => _requierePaseLista = v),
              ),
              if (_requierePaseLista && _clasesProfesor.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: _claseSeleccionadaId,
                    decoration: const InputDecoration(
                        labelText: 'Vincular materia / clase'),
                    items: [
                      for (final m in _clasesProfesor)
                        DropdownMenuItem(
                          value: (m['clase_id'] ?? m['id']).toString(),
                          child: Text(
                            (m['nombre'] ?? m['nom_mat'] ?? 'Clase').toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _claseSeleccionadaId = v),
                  ),
                ),
              const SizedBox(height: AppSpacing.xs),
              PrimaryButton(
                label:
                    _isSubmitting ? 'Reservando...' : 'Confirmar reservación',
                icon: Icons.meeting_room_outlined,
                expand: true,
                loading: _isSubmitting,
                onPressed: _reservar,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _disponibilidad() {
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        for (final s in _salones)
          StatusChip.custom(
            label:
                '${s['numero'] ?? ''} · ${_salonEstaDisponible(s) ? 'Libre' : 'Ocupado'}',
            icon: _salonEstaDisponible(s) ? Icons.check_circle : Icons.lock,
            accent:
                _salonEstaDisponible(s) ? sem.presenteText : sem.faltaAccent,
            textColor: sem.onStatusText,
          ),
      ],
    );
  }

  Widget _buildReservacionCard(Map<String, dynamic> r) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    final resId = r['id']?.toString() ?? '';
    final salon = (r['salon_numero'] ?? r['salon'] ?? 'Salón').toString();
    final materia = (r['materia'] ?? '').toString();
    final motivo = (r['motivo'] ?? '').toString();
    final estado = (r['estado'] ?? 'reservado').toString();
    final claseId = (r['clase_id'] ?? r['claseId'] ?? '').toString();

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.meeting_room, color: scheme.primary),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Salón $salon · $materia',
                    style: t.titleMedium?.copyWith(color: scheme.primary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            StatusChip.custom(
              label: estado.replaceAll('_', ' '),
              icon: estado == 'en_uso'
                  ? Icons.play_circle
                  : Icons.event_available,
              accent: estado == 'en_uso' ? sem.presenteText : sem.justificado,
              textColor: sem.onStatusText,
            ),
            if (motivo.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(motivo, style: t.bodyMedium),
            ],
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                if (estado != 'en_uso')
                  PrimaryButton(
                    label: 'Check-in',
                    icon: Icons.login,
                    onPressed: () => _checkIn(resId),
                  ),
                if (claseId.isNotEmpty)
                  SecondaryButton(
                    label: 'QR pase',
                    icon: Icons.qr_code_2,
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ClaseQrScreen(
                          claseId: claseId,
                          nombreMateria: materia,
                          grupo: salon,
                          reservacionId: resId,
                        ),
                      ),
                    ),
                  ),
                SecondaryButton(
                  label: 'Liberar',
                  icon: Icons.logout,
                  onPressed: () => _liberar(resId),
                ),
                SecondaryButton(
                  label: 'Cancelar',
                  icon: Icons.cancel_outlined,
                  onPressed: () => _cancelar(resId),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
