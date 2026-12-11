import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../service/api_result.dart';
import '../service/api_service.dart';
import '../service/connectivity_service.dart';
import '../service/screen_security_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/ui.dart';

/// Agrupa un código numérico en bloques de 3 ("123456" -> "123 456").
String agruparCodigo(String codigo) {
  final limpio = codigo.replaceAll(RegExp(r'\s'), '');
  final b = StringBuffer();
  for (var i = 0; i < limpio.length; i++) {
    if (i > 0 && i % 3 == 0) b.write(' ');
    b.write(limpio[i]);
  }
  return b.toString();
}

class _CodigoInicio {
  _CodigoInicio({
    required this.codigo,
    required this.numerico,
    required this.expiraAt,
    required this.totalSegundos,
  });

  /// Texto que se codifica en el QR (p. ej. "PIN_123456_a1b2c3d4").
  final String codigo;

  /// Código de 6 dígitos para el teclado del lector.
  final String numerico;
  final DateTime expiraAt;
  final int totalSegundos;
}

/// Muestra el código DINÁMICO (6 dígitos + QR) con el que el profesor inicia su
/// clase en cualquier lector: teclea [A] → código → [#], o escanea el QR sin
/// pulsar [A]. El código es de un solo uso y vigente ~5 minutos; al expirar se
/// renueva solo (generar uno nuevo revoca el anterior).
class IniciarClaseLectorScreen extends StatefulWidget {
  const IniciarClaseLectorScreen({
    super.key,
    required this.claseId,
    required this.nombreMateria,
    required this.grupo,
    this.reservacionId,
    this.now,
    this.api,
  });

  final String claseId;
  final String nombreMateria;
  final String grupo;
  final String? reservacionId;

  /// Reloj inyectable (pruebas). Por defecto `DateTime.now`.
  final DateTime Function()? now;

  /// Servicio inyectable (pruebas). Por defecto el singleton.
  final ApiService? api;

  @override
  State<IniciarClaseLectorScreen> createState() =>
      _IniciarClaseLectorScreenState();
}

class _IniciarClaseLectorScreenState extends State<IniciarClaseLectorScreen>
    with WidgetsBindingObserver {
  static const int _vigenciaPorDefecto = 300;

  late final ApiService _api = widget.api ?? ApiService();
  final ScreenSecurityService _screenSecurity = ScreenSecurityService();
  final ConnectivityService _connectivity = ConnectivityService();

  DateTime _ahora() => (widget.now ?? DateTime.now)();

  bool _cargando = true;
  bool _generando = false;
  bool _pausada = false;
  ApiResult<Map<String, dynamic>>? _error;
  _CodigoInicio? _codigo;
  int _restante = 0;
  Timer? _timer;
  StreamSubscription<void>? _screenshotSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _screenSecurity.acquire();
    _screenshotSub = _screenSecurity.onScreenshotAttempt.listen((_) {
      // El código es sensible: una captura lo invalida y se emite otro.
      if (mounted) _generar();
    });
    _generar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _screenshotSub?.cancel();
    _screenSecurity.release();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (mounted) setState(() => _pausada = true);
    } else if (state == AppLifecycleState.resumed) {
      if (mounted) setState(() => _pausada = false);
      _screenSecurity.refreshCaptureStatus();
      final c = _codigo;
      if (c != null && !_ahora().isBefore(c.expiraAt)) _generar();
    }
  }

  Future<void> _generar() async {
    if (_generando) return;
    setState(() {
      _generando = true;
      _error = null;
    });
    final r = await _api.generarCodigoInicioClaseResult(
      claseId: widget.claseId,
      reservacionId: widget.reservacionId,
    );
    if (!mounted) return;

    final d = r.isSuccess ? r.data : null;
    final codigo = (d?['codigo'] ?? '').toString();
    final numerico = (d?['codigo_numerico'] ?? d?['codigoNumerico'] ?? '')
        .toString()
        .replaceAll(RegExp(r'\D'), '');
    if (d == null || codigo.isEmpty || numerico.isEmpty) {
      _timer?.cancel();
      setState(() {
        _generando = false;
        _cargando = false;
        _codigo = null;
        _error = r.isSuccess
            ? ApiResult.failure(
                message: 'El servidor no devolvió un código válido.')
            : r;
      });
      return;
    }

    final rawTotal = d['segundos_vigencia'] ?? d['segundosVigencia'];
    var total = rawTotal is num
        ? rawTotal.toInt()
        : int.tryParse('$rawTotal') ?? _vigenciaPorDefecto;
    if (total <= 0) total = _vigenciaPorDefecto;
    final rawExp = d['expira_at'] ?? d['expiraAt'];
    var parsed = DateTime.tryParse('$rawExp')?.toLocal();
    // Reloj del dispositivo desfasado: no entrar en un ciclo de renovaciones.
    if (parsed == null || !parsed.isAfter(_ahora())) {
      parsed = _ahora().add(Duration(seconds: total));
    }
    final exp = parsed;
    setState(() {
      _codigo = _CodigoInicio(
        codigo: codigo,
        numerico: numerico,
        expiraAt: exp,
        totalSegundos: total,
      );
      _restante = _segundosHasta(exp);
      _generando = false;
      _cargando = false;
      _error = null;
    });
    _iniciarTimer();
  }

  int _segundosHasta(DateTime exp) {
    final ms = exp.difference(_ahora()).inMilliseconds;
    return ms <= 0 ? 0 : (ms / 1000).ceil();
  }

  void _iniciarTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      final c = _codigo;
      if (!mounted || c == null) {
        t.cancel();
        return;
      }
      final left = _segundosHasta(c.expiraAt);
      if (left <= 0) {
        t.cancel();
        setState(() => _restante = 0);
        // Renovación automática; si falla se muestra el error con Reintentar.
        _generar();
      } else {
        setState(() => _restante = left);
      }
    });
  }

  String _mmss(int s) {
    final c = s < 0 ? 0 : s;
    return '${(c ~/ 60).toString().padLeft(2, '0')}:${(c % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return SessionWrapper(
      child: Scaffold(
        appBar: AppTopBar(
          title: 'Iniciar en el lector',
          subtitle: '${widget.nombreMateria} · ${widget.grupo}',
        ),
        body: SingleChildScrollView(
          child: ContentFrame(
            form: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _encabezado(context),
                const SizedBox(height: AppSpacing.md),
                ValueListenableBuilder<bool>(
                  valueListenable: _screenSecurity.isCaptured,
                  builder: (context, capturada, _) {
                    if (capturada || _pausada) return _oculto(context);
                    if (_cargando) return _cargandoBox(context);
                    if (_codigo == null) return _errorBox(context);
                    return _contenido(context, _codigo!);
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                _nota(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _encabezado(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      header: true,
      child: Text(
        '${widget.nombreMateria} · ${widget.grupo}',
        textAlign: TextAlign.center,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: t.titleLarge
            ?.copyWith(color: scheme.primary, fontWeight: FontWeight.w800),
      ),
    );
  }

  Widget _cargandoBox(BuildContext context) => const Card(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: AppSpacing.sm),
                Text('Generando código...'),
              ],
            ),
          ),
        ),
      );

  Widget _contenido(BuildContext context, _CodigoInicio c) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    final urgente = _restante <= 30;
    final progreso = (_restante / c.totalSegundos).clamp(0.0, 1.0);
    final agrupado = agruparCodigo(c.numerico);
    final regenerando = _generando;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Opción 1 · En el lector pulsa [A], teclea el código y [#]',
              textAlign: TextAlign.center,
              style: t.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Semantics(
              label:
                  'Código de inicio de clase: ${c.numerico.split('').join(' ')}',
              excludeSemantics: true,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.md,
                ),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: scheme.secondary, width: 1.5),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    agrupado,
                    key: const ValueKey('codigo-numerico'),
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontFamilyFallback: const [
                        'RobotoMono',
                        'Courier New',
                        'Courier',
                      ],
                      fontSize: 48,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 4,
                      color: scheme.primary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Opción 2 · Escanea este QR en el lector (sin pulsar [A]). Escanéalo o tecléalo otra vez para cerrar la clase',
              textAlign: TextAlign.center,
              style: t.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            LayoutBuilder(builder: (context, box) {
              final side = math.min(box.maxWidth * 0.7, 260.0);
              return Center(
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: scheme.outlineVariant, width: 2),
                  ),
                  child: Semantics(
                    label: 'Código QR de inicio de clase',
                    image: true,
                    child: QrImageView(
                      key: ValueKey('qr-${c.codigo}'),
                      data: c.codigo,
                      version: QrVersions.auto,
                      size: side,
                      backgroundColor: Colors.white,
                      eyeStyle: QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: scheme.primary,
                      ),
                      dataModuleStyle: QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(height: AppSpacing.md),
            Semantics(
              liveRegion: true,
              label: _restante <= 0
                  ? 'El código expiró'
                  : 'Vigencia: ${_restante > 60 ? '${(_restante / 60).ceil()} minutos' : '${(_restante / 10).ceil() * 10} segundos'}',
              excludeSemantics: true,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    urgente ? Icons.warning_amber_rounded : Icons.schedule,
                    size: 18,
                    color: urgente ? sem.faltaAccent : scheme.secondary,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(
                    child: Text(
                      'Vence en ${_mmss(_restante)}',
                      key: const ValueKey('cuenta-regresiva'),
                      style: t.titleMedium?.copyWith(color: sem.onStatusText),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: LinearProgressIndicator(
                key: const ValueKey('barra-vigencia'),
                value: progreso,
                minHeight: 8,
                color: urgente ? sem.faltaAccent : scheme.secondary,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            SecondaryButton(
              label: regenerando ? 'Generando...' : 'Generar otro',
              icon: Icons.refresh,
              expand: true,
              onPressed: regenerando ? null : _generar,
            ),
          ],
        ),
      ),
    );
  }

  Widget _nota(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Text(
      'El código sirve para iniciar y cerrar la clase: escanéalo o tecléalo otra vez para cerrarla. '
      'Con una clase activa puedes teclear el código directamente y pulsar [#]. '
      'Se renueva solo y caduca en 5 minutos; la clase también se cierra sola al terminar.',
      textAlign: TextAlign.center,
      style: t.bodySmall?.copyWith(color: scheme.onSurfaceVariant, height: 1.4),
    );
  }

  Widget _oculto(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: sem.pendiente, width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.visibility_off, color: sem.pendiente, size: 52),
          const SizedBox(height: AppSpacing.sm),
          Text('Código oculto por seguridad',
              textAlign: TextAlign.center,
              style: t.titleMedium?.copyWith(color: sem.onStatusText)),
          const SizedBox(height: AppSpacing.xs),
          Text(
            _pausada
                ? 'La vista se protegió al cambiar de aplicación.'
                : 'Se detectó grabación o transmisión de pantalla activa.',
            textAlign: TextAlign.center,
            style: t.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _errorBox(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    final e = _error;
    final sinConexion =
        (e?.networkError ?? false) || !_connectivity.isOnline.value;
    final prohibido = e?.isForbidden ?? false;
    final accent = sinConexion ? sem.pendiente : scheme.error;
    final titulo = prohibido
        ? 'Solo el titular puede iniciar esta clase'
        : sinConexion
            ? 'Sin conexión para generar el código'
            : 'No se pudo generar el código';
    final mensaje = prohibido
        ? 'No eres el profesor titular de esta clase.'
        : sinConexion
            ? 'El código dinámico requiere conexión a internet y nunca se guarda en el dispositivo.'
            : (e?.userMessage ?? 'No se pudo completar la operación.');
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: accent),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            prohibido
                ? Icons.lock_outline
                : sinConexion
                    ? Icons.wifi_off_rounded
                    : Icons.error_outline,
            color: accent,
            size: 46,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(titulo,
              textAlign: TextAlign.center,
              style: t.titleMedium?.copyWith(color: sem.onStatusText)),
          const SizedBox(height: AppSpacing.xs),
          Text(mensaje, textAlign: TextAlign.center, style: t.bodyMedium),
          const SizedBox(height: AppSpacing.sm),
          SecondaryButton(
            label: _generando ? 'Generando...' : 'Reintentar',
            icon: Icons.refresh,
            onPressed: _generando ? null : _generar,
          ),
        ],
      ),
    );
  }
}
