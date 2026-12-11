import 'package:flutter/material.dart';

import '../service/api_service.dart';
import '../service/connectivity_service.dart';
import '../service/psicologia_slots.dart';
import '../service/session_wrapper.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/ui.dart';
import '../ui/date_format.dart';
import 'psicologia_widgets.dart';

/// Resultado de agendar con éxito (para destacar la cita nueva en "Mis citas").
class AgendarResultado {
  final String? citaId;
  final String fecha; // yyyy-MM-dd
  final String horaInicio; // HH:mm
  const AgendarResultado(
      {this.citaId, required this.fecha, required this.horaInicio});
}

/// Pasos del flujo (el paso 1, "Elige a tu psicólogo", es la lista previa).
enum _Paso { dia, hora, confirmar }

/// Flujo en pantalla completa para agendar con un psicólogo ya elegido:
/// 2) día, 3) hora, 4) confirmación.
class AgendarCitaScreen extends StatefulWidget {
  const AgendarCitaScreen({
    super.key,
    required this.alumnoId,
    required this.psicologo,
    this.citasPropias = const [],
    this.reloj,
  });

  final String alumnoId;
  final PsicologoDisponible psicologo;

  /// Citas del propio alumno (JSON del backend): también ocupan su agenda.
  final List<Map<String, dynamic>> citasPropias;

  /// Reloj inyectable para pruebas.
  final DateTime Function()? reloj;

  @override
  State<AgendarCitaScreen> createState() => _AgendarCitaScreenState();
}

class _AgendarCitaScreenState extends State<AgendarCitaScreen> {
  static const int _pasoDias = 21;

  final ApiService _api = ApiService();
  final TextEditingController _motivoCtrl = TextEditingController();

  _Paso _paso = _Paso.dia;
  bool _cargando = true;
  bool _sinVerificarOcupados = false;
  bool _guardando = false;
  int _horizonte = _pasoDias;
  DateTime? _fecha;
  FranjaCita? _franja;
  String? _error;
  String? _aviso;

  List<HorarioOcupado> _remotos = const [];
  final List<HorarioOcupado> _locales = [];
  late final List<HorarioOcupado> _propios;

  DateTime _ahora() => (widget.reloj ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _propios = ocupadosDeCitas(widget.citasPropias);
    _cargarOcupados();
  }

  @override
  void dispose() {
    _motivoCtrl.dispose();
    super.dispose();
  }

  List<HorarioOcupado> get _ocupados => [..._remotos, ..._propios, ..._locales];

  /// Pide al backend los horarios ocupados del psicólogo (todos los alumnos).
  /// Si falla (p. ej. 404 porque aún no existe), se calcula solo con las citas
  /// propias y el 409 del servidor sigue siendo la validación final.
  Future<void> _cargarOcupados() async {
    final hoy = _ahora();
    final fin = DateTime(hoy.year, hoy.month, hoy.day + kCitaHorizonteDias);
    final r = await _api.getHorariosOcupadosPsicologoResult(
      widget.psicologo.id,
      formatoFechaIso(hoy),
      formatoFechaIso(fin),
    );
    if (!mounted) return;
    setState(() {
      _cargando = false;
      if (r.data != null) {
        _remotos = parseHorariosOcupados(r.data!);
        _sinVerificarOcupados = false;
      } else {
        _remotos = const [];
        _sinVerificarOcupados = true;
      }
    });
  }

  int get _numeroPaso => _paso.index + 2;

  String get _tituloPaso => switch (_paso) {
        _Paso.dia => 'Elige el día',
        _Paso.hora => 'Elige la hora',
        _Paso.confirmar => 'Confirma',
      };

  void _atras() {
    if (_guardando) return;
    switch (_paso) {
      case _Paso.dia:
        Navigator.of(context).pop();
      case _Paso.hora:
        setState(() {
          _paso = _Paso.dia;
          _franja = null;
          _aviso = null;
        });
      case _Paso.confirmar:
        setState(() {
          _paso = _Paso.hora;
          _error = null;
        });
    }
  }

  Future<void> _confirmar() async {
    final fecha = _fecha;
    final franja = _franja;
    if (fecha == null || franja == null) return;
    if (!ConnectivityService().isOnline.value) {
      setState(() =>
          _error = 'Necesitas conexión a internet para agendar una cita.');
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    final r = await _api.agendarCitaPsicologicaResult(
      alumnoId: widget.alumnoId,
      psicologoId: widget.psicologo.id,
      fecha: formatoFechaIso(fecha),
      horaInicio: franja.inicio,
      horaFin: franja.fin,
      motivo: _motivoCtrl.text,
    );
    if (!mounted) return;
    if (r.isSuccess) {
      Navigator.of(context).pop(AgendarResultado(
        citaId: r.data?['id']?.toString(),
        fecha: formatoFechaIso(fecha),
        horaInicio: franja.inicio,
      ));
      return;
    }
    if (r.isConflict) {
      // Otro alumno ocupó el hueco: marcarlo, volver a la hora y recargar.
      setState(() {
        _guardando = false;
        _locales.add(HorarioOcupado(
            formatoFechaIso(fecha), franja.inicioMin, franja.finMin));
        _franja = null;
        _paso = _Paso.hora;
        _aviso = 'Ese horario acaba de ocuparse. Elige otra hora.';
      });
      await _cargarOcupados();
      return;
    }
    setState(() {
      _guardando = false;
      _error = mensajeAgendarCita(r);
    });
  }

  // ─── Construcción ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SessionWrapper(
      child: PopScope(
        canPop: _paso == _Paso.dia && !_guardando,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _atras();
        },
        child: Scaffold(
          backgroundColor: scheme.surfaceContainerLow,
          appBar: AppTopBar(
            title: 'Agendar cita',
            subtitle: 'Paso $_numeroPaso de 4 · $_tituloPaso',
            automaticallyImplyLeading: false,
            leading: IconButton(
              tooltip: 'Atrás',
              icon: const Icon(Icons.arrow_back),
              onPressed: _guardando ? null : _atras,
            ),
          ),
          bottomNavigationBar: _barraInferior(),
          body: Column(
            children: [
              LinearProgressIndicator(
                value: _numeroPaso / 4,
                minHeight: 4,
                backgroundColor: scheme.surfaceContainerHigh,
              ),
              Expanded(
                child: ListaCentrada(
                  children: [
                    _EncabezadoPsicologo(psicologo: widget.psicologo),
                    const SizedBox(height: AppSpacing.md),
                    if (_cargando)
                      const Padding(
                        padding: EdgeInsets.all(AppSpacing.xl),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else ...[
                      if (_sinVerificarOcupados && _paso != _Paso.confirmar)
                        _Nota(
                          icon: Icons.info_outline,
                          texto:
                              'No pudimos verificar los horarios que ya reservaron otros alumnos. '
                              'Si alguno está ocupado, te avisaremos al confirmar.',
                        ),
                      switch (_paso) {
                        _Paso.dia => _pasoDia(),
                        _Paso.hora => _pasoHora(),
                        _Paso.confirmar => _pasoConfirmar(),
                      },
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget? _barraInferior() {
    if (_cargando || _paso == _Paso.dia) return null;
    final scheme = Theme.of(context).colorScheme;
    final esConfirmar = _paso == _Paso.confirmar;
    return Material(
      color: scheme.surface,
      elevation: 8,
      child: SafeArea(
        child: Align(
          heightFactor: 1,
          alignment: Alignment.center,
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppLayout.maxContentWidth),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: PrimaryButton(
                label: esConfirmar ? 'Confirmar cita' : 'Continuar',
                icon: esConfirmar ? Icons.check : Icons.arrow_forward,
                expand: true,
                loading: _guardando,
                onPressed: esConfirmar
                    ? _confirmar
                    : (_franja == null
                        ? null
                        : () => setState(() {
                              _paso = _Paso.confirmar;
                              _error = null;
                            })),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Paso 2: día.
  Widget _pasoDia() {
    final t = Theme.of(context).textTheme;
    final ahora = _ahora();
    final dias = diasDisponibles(
      bloques: widget.psicologo.bloques,
      ocupados: _ocupados,
      horizonteDias: _horizonte,
      ahora: ahora,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Elige el día',
          subtitle: 'Solo se muestran los días en que atiende.',
        ),
        const SizedBox(height: AppSpacing.xs),
        if (dias.isEmpty)
          _Nota(
            icon: Icons.event_busy_outlined,
            texto:
                'No hay días con horarios libres en los próximos $_horizonte días.',
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final d in dias) ...[
                  _DiaItem(
                    dia: d,
                    ahora: ahora,
                    onTap: d.completo
                        ? null
                        : () => setState(() {
                              _fecha = d.fecha;
                              _franja = null;
                              _aviso = null;
                              _paso = _Paso.hora;
                            }),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ],
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Mostrando los próximos $_horizonte días.',
          style: t.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        if (_horizonte < kCitaHorizonteDias)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _horizonte =
                  (_horizonte + _pasoDias).clamp(0, kCitaHorizonteDias)),
              icon: const Icon(Icons.expand_more),
              label: const Text('Ver más fechas'),
            ),
          ),
      ],
    );
  }

  // Paso 3: hora.
  Widget _pasoHora() {
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final fecha = _fecha!;
    final franjas = franjasDelDia(
      bloques: widget.psicologo.bloques,
      fecha: fecha,
      ocupados: _ocupados,
      ahora: _ahora(),
    );
    final libres = franjas.where((f) => !f.ocupada).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Elige la hora',
          subtitle:
              '${fechaConDiaCap(fecha)} · citas de $kCitaDuracionMinutos minutos',
        ),
        if (_aviso != null) ...[
          const SizedBox(height: AppSpacing.xs),
          _Nota(
              icon: Icons.warning_amber_rounded, texto: _aviso!, alerta: true),
        ],
        const SizedBox(height: AppSpacing.xs),
        if (franjas.isEmpty || libres == 0)
          const _Nota(
            icon: Icons.event_busy_outlined,
            texto: 'Ya no quedan horarios libres este día. Elige otro día.',
          ),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            for (final f in franjas)
              ChoiceChip(
                showCheckmark: false,
                avatar: f.ocupada
                    ? Icon(Icons.block,
                        size: 18, color: scheme.onSurfaceVariant)
                    : null,
                label: Text(
                  f.ocupada
                      ? '${f.franja.inicio} – ${f.franja.fin} · Ocupado'
                      : '${f.franja.inicio} – ${f.franja.fin}',
                ),
                selected: !f.ocupada && _franja == f.franja,
                selectedColor: scheme.primary,
                disabledColor: scheme.surfaceContainerHigh,
                labelStyle: t.labelLarge?.copyWith(
                  color: f.ocupada
                      ? scheme.onSurfaceVariant
                      : (_franja == f.franja
                          ? scheme.onPrimary
                          : scheme.primary),
                  decoration: f.ocupada ? TextDecoration.lineThrough : null,
                ),
                onSelected: f.ocupada
                    ? null
                    : (_) => setState(() {
                          _franja = f.franja;
                          _aviso = null;
                        }),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Las horas marcadas como "Ocupado" ya fueron reservadas y no se pueden elegir.',
          style: t.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }

  // Paso 4: confirmar.
  Widget _pasoConfirmar() {
    final scheme = Theme.of(context).colorScheme;
    final fecha = _fecha!;
    final franja = _franja!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Revisa tu cita',
          subtitle: 'Confirma que los datos sean correctos.',
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DatoFila(
                  icon: Icons.psychology_outlined,
                  label: 'Psicólogo',
                  value: widget.psicologo.nombre,
                ),
                DatoFila(
                  icon: Icons.calendar_month_outlined,
                  label: 'Fecha',
                  value: fechaConDiaCap(fecha),
                ),
                DatoFila(
                  icon: Icons.schedule,
                  label: 'Hora',
                  value: '${franja.inicio} – ${franja.fin}',
                ),
                DatoFila(
                  icon: Icons.timer_outlined,
                  label: 'Duración',
                  value: '$kCitaDuracionMinutos minutos',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Motivo de consulta (opcional)',
          controller: _motivoCtrl,
          maxLines: 3,
          enabled: !_guardando,
          prefixIcon: Icons.lock_outline,
          helper: 'Es confidencial: solo lo verá tu psicólogo.',
        ),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.error_outline, size: 20, color: scheme.error),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  _error!,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: scheme.error),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Banner con el psicólogo elegido (visible en todos los pasos).
class _EncabezadoPsicologo extends StatelessWidget {
  const _EncabezadoPsicologo({required this.psicologo});
  final PsicologoDisponible psicologo;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Row(
          children: [
            PsicologoAvatar(nombre: psicologo.nombre),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Cita con',
                      style: t.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant)),
                  Text(psicologo.nombre, style: t.titleMedium),
                  Text(
                    'Atiende: ${psicologo.diasQueAtiende.join(', ')}',
                    style:
                        t.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Aviso corto con ícono (información o alerta).
class _Nota extends StatelessWidget {
  const _Nota({required this.icon, required this.texto, this.alerta = false});
  final IconData icon;
  final String texto;
  final bool alerta;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: alerta ? scheme.surface : scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: alerta ? sem.retardoAccent : scheme.outlineVariant,
          width: alerta ? 1.5 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon,
              size: 20, color: alerta ? sem.retardoAccent : scheme.secondary),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(texto, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

/// Elemento de la tira horizontal de días.
class _DiaItem extends StatelessWidget {
  const _DiaItem({required this.dia, required this.ahora, this.onTap});
  final DiaDisponible dia;
  final DateTime ahora;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final f = dia.fecha;
    final rel = etiquetaRelativa(f, ahora);
    final libresTxt = dia.completo
        ? 'Completo'
        : (dia.libres == 1 ? '1 libre' : '${dia.libres} libres');
    final habilitado = onTap != null;
    final fg = habilitado ? scheme.primary : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      enabled: habilitado,
      label: '${fechaConDiaCap(f)}, $libresTxt',
      excludeSemantics: true,
      child: Material(
        color: habilitado ? scheme.surface : scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(
              color: habilitado ? scheme.secondary : scheme.outlineVariant),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 84, minHeight: 88),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(rel ?? diaCorto(f),
                      style: t.labelLarge?.copyWith(color: fg)),
                  Text('${f.day}',
                      style: t.titleLarge
                          ?.copyWith(color: fg, fontWeight: FontWeight.w700)),
                  Text(mesCorto(f), style: t.bodySmall?.copyWith(color: fg)),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(libresTxt,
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
