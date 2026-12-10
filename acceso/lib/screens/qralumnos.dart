import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_font_sizes.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../service/api_service.dart';
import '../service/connectivity_service.dart';
import '../service/screen_security_service.dart';
import '../service/session_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_colors.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/ui.dart';
import '../widgets/common_widgets.dart';

/// Convierte un código de rol del backend a etiqueta legible en español.
String formatRoleLabel(String? rawRole) {
  switch ((rawRole ?? '').trim().toLowerCase()) {
    case 'admin':
      return 'Administrador';
    case 'administrativo':
      return 'Administrativo';
    case 'profesor':
      return 'Profesor / Docente';
    case 'tutor':
      return 'Tutor de Grupo';
    case 'alumno':
      return 'Estudiante';
    case 'seguridad':
      return 'Seguridad Campus';
    case 'psicologo':
      return 'Psicología';
    case 'marketing':
      return 'Marketing y Comunicación';
    default:
      if (rawRole == null || rawRole.trim().isEmpty) return 'Usuario';
      final clean = rawRole.trim();
      return '${clean[0].toUpperCase()}${clean.substring(1)}';
  }
}

class QRScreen extends StatefulWidget {
  final String userId;

  const QRScreen({super.key, required this.userId});

  @override
  State<QRScreen> createState() => _QRScreenState();
}

class _QRScreenState extends State<QRScreen> with WidgetsBindingObserver {
  final ApiService _apiService = ApiService();
  final ScreenSecurityService _screenSecurity = ScreenSecurityService();
  final ConnectivityService _connectivity = ConnectivityService();

  Map<String, dynamic>? _userData;
  String? _qrCodeData;
  DateTime? _expiresAt;
  bool _isLoading = true;
  bool _isRegenerating = false;
  bool _qrExpirado = false;
  bool _isPaused = false;
  String? _errorMessage;
  int _remainingSeconds = 180;

  Timer? _countdownTimer;
  StreamSubscription<void>? _screenshotSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _screenSecurity.acquire();
    _screenshotSub = _screenSecurity.onScreenshotAttempt.listen((_) {
      _onScreenshotDetected();
    });
    _connectivity.isOnline.addListener(_onConnectivityChanged);
    _cargarTodo();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    _screenshotSub?.cancel();
    _connectivity.isOnline.removeListener(_onConnectivityChanged);
    _screenSecurity.release();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (mounted) {
        setState(() => _isPaused = true);
      }
    } else if (state == AppLifecycleState.resumed) {
      if (mounted) {
        setState(() => _isPaused = false);
      }
      _screenSecurity.refreshCaptureStatus();
      if (_qrCodeData == null ||
          _qrExpirado ||
          (_expiresAt != null && DateTime.now().isAfter(_expiresAt!))) {
        _regenerarQR();
      }
    }
  }

  void _onConnectivityChanged() {
    if (_connectivity.isOnline.value &&
        _qrCodeData == null &&
        !_isRegenerating) {
      _regenerarQR();
    }
  }

  Future<void> _onScreenshotDetected() async {
    final oldCode = _qrCodeData;
    if (mounted) {
      setState(() {
        _qrCodeData = null;
        _qrExpirado = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Captura de pantalla detectada. Por seguridad tu QR anterior fue revocado y se emitirá uno nuevo.',
          ),
          backgroundColor: AppColors.dangerRed,
          duration: Duration(seconds: 4),
        ),
      );
    }
    if (oldCode != null && oldCode.isNotEmpty) {
      unawaited(_apiService.marcarQRUserComoUsado(oldCode));
    }
    await _regenerarQR();
  }

  Future<void> _cargarTodo() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final user = await _apiService.getUserById(widget.userId);
    if (mounted) {
      final session = SessionService();
      setState(() {
        _userData = user ??
            {
              'id': widget.userId,
              'nombre': session.nombre ?? 'Usuario',
              'rol': session.rol ?? 'alumno',
              'roles': session.roles,
              'matricula': session.matricula,
              'numero_empleado': session.numeroEmpleado,
              'grupo': session.grupo,
              'imagen_url': session.imagenUrl,
            };
      });
    }

    await _generarNuevoQr(silentLoader: true);

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _generarNuevoQr({bool silentLoader = false}) async {
    if (!silentLoader && mounted) {
      setState(() {
        _isRegenerating = true;
        _errorMessage = null;
      });
    }

    final result = await _apiService.generateNewQRUser(widget.userId);
    if (!mounted) return;

    if (result != null) {
      final code =
          (result['codigo'] ?? result['qr_codigo'] ?? result['id'])?.toString();
      DateTime? expiresAt;
      final rawExp = result['expira_at'] ?? result['expiraAt'];
      if (rawExp != null) {
        expiresAt = DateTime.tryParse(rawExp.toString())?.toLocal();
      }
      final diff = expiresAt != null
          ? expiresAt.difference(DateTime.now()).inSeconds
          : 180;
      final safeSeconds = diff > 0 ? diff : 180;

      if (code != null && code.isNotEmpty) {
        setState(() {
          _qrCodeData = code;
          _expiresAt =
              expiresAt ?? DateTime.now().add(Duration(seconds: safeSeconds));
          _remainingSeconds = safeSeconds;
          _qrExpirado = false;
          _errorMessage = null;
          _isRegenerating = false;
        });
        _iniciarTimer();
        return;
      }
    }

    _countdownTimer?.cancel();
    setState(() {
      _isRegenerating = false;
      _qrCodeData = null;
      _qrExpirado = true;
      _errorMessage = _apiService.lastError ??
          'No fue posible generar tu QR dinámico en este momento.';
    });
  }

  Future<void> _regenerarQR() async {
    if (_isRegenerating) return;
    await _generarNuevoQr();
  }

  void _iniciarTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final nextSeconds = _expiresAt != null
          ? _expiresAt!.difference(DateTime.now()).inSeconds
          : _remainingSeconds - 1;

      if (nextSeconds <= 0) {
        timer.cancel();
        setState(() {
          _remainingSeconds = 0;
          _qrExpirado = true;
        });
        if (_connectivity.isOnline.value) {
          _regenerarQR();
        }
      } else {
        setState(() => _remainingSeconds = nextSeconds);
      }
    });
  }

  void _onExitScreen() {
    final code = _qrCodeData;
    if (code != null && code.isNotEmpty && _connectivity.isOnline.value) {
      unawaited(_apiService.marcarQRUserComoUsado(code));
    }
  }

  String _formatDuration(int totalSeconds) {
    final clamped = totalSeconds < 0 ? 0 : totalSeconds;
    final mins = (clamped ~/ 60).toString().padLeft(2, '0');
    final secs = (clamped % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  bool get _esProfesor {
    final rol = (SessionService().rol ?? _userData?['rol']?.toString() ?? '')
        .trim()
        .toLowerCase();
    return rol == 'profesor';
  }

  String get _tituloQr =>
      _esProfesor ? 'QR para iniciar o cerrar clase' : 'QR para pase de lista';

  String get _instruccionesQr => _esProfesor
      ? 'Escanéalo en el lector del salón para iniciar tu clase y de nuevo para cerrarla. Cada escaneo usa un QR nuevo; caduca automáticamente y nunca se almacena localmente.'
      : 'Úsalo solo en el lector del salón con la clase iniciada: escanéalo al entrar (primeros 5 minutos) y de nuevo al salir (últimos 5 minutos). Cada escaneo usa un QR nuevo; caduca automáticamente y nunca se almacena localmente.';

  /// Etiqueta accesible de la cuenta regresiva (se actualiza en pasos para no
  /// saturar al lector de pantalla).
  String get _vigenciaSemantica {
    if (_qrExpirado || _remainingSeconds <= 0) return 'El QR expiró';
    if (_remainingSeconds > 60) {
      return 'Vigencia: ${(_remainingSeconds / 60).ceil()} minutos';
    }
    return 'Quedan ${((_remainingSeconds / 10).ceil()) * 10} segundos de vigencia';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final nombre = _userData?['nombre']?.toString() ??
        SessionService().nombre ??
        'Usuario';
    final rolPrincipal =
        _userData?['rol']?.toString() ?? SessionService().rol ?? 'alumno';
    final matricula = _userData?['matricula']?.toString();
    final numeroEmpleado = _userData?['numero_empleado']?.toString() ??
        _userData?['numeroEmpleado']?.toString();
    final grupo = _userData?['grupo']?.toString();
    final imagenUrl =
        _userData?['imagen_url']?.toString() ?? SessionService().imagenUrl;
    final idLine = (matricula != null && matricula.trim().isNotEmpty)
        ? 'Matrícula: $matricula'
        : ((numeroEmpleado != null && numeroEmpleado.trim().isNotEmpty)
            ? 'No. Empleado: $numeroEmpleado'
            : null);

    return SessionWrapper(
      child: PopScope(
        canPop: true,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) {
            _onExitScreen();
          }
        },
        child: Scaffold(
          backgroundColor: scheme.surfaceContainerLow,
          appBar: AppTopBar(
            title: 'CONTROL+',
            actions: [
              AppAction(
                icon: Icons.refresh,
                label: 'Renovar QR',
                onPressed: _isRegenerating ? () {} : _regenerarQR,
              ),
            ],
          ),
          body: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  child: ContentFrame(
                    form: true,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Align(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                  vertical: AppSpacing.xxs + 2,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainer,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.xl),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.verified_user,
                                        size: 16, color: scheme.secondary),
                                    const SizedBox(width: AppSpacing.xs),
                                    Flexible(
                                      child: Text(
                                        'Pantalla protegida contra capturas',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: scheme.primary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Semantics(
                              header: true,
                              child: Text(
                                _tituloQr,
                                textAlign: TextAlign.center,
                                style: textTheme.titleLarge?.copyWith(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Row(
                              children: [
                                ClipOval(
                                  child: SizedBox(
                                    width: 56,
                                    height: 56,
                                    child: SafeNetworkImage(
                                      url: imagenUrl,
                                      width: 56,
                                      height: 56,
                                      fallback: CircleAvatar(
                                        radius: 28,
                                        backgroundColor: scheme.primary,
                                        child: Text(
                                          nombre.isNotEmpty
                                              ? nombre[0].toUpperCase()
                                              : 'U',
                                          style: textTheme.titleLarge?.copyWith(
                                              color: scheme.onPrimary),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        nombre,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.titleMedium
                                            ?.copyWith(color: scheme.primary),
                                      ),
                                      const SizedBox(height: AppSpacing.xxs),
                                      Wrap(
                                        spacing: AppSpacing.xs,
                                        runSpacing: AppSpacing.xxs,
                                        children: [
                                          _badgeChip(
                                              formatRoleLabel(rolPrincipal)),
                                          if (grupo != null &&
                                              grupo.trim().isNotEmpty)
                                            _badgeChip('Grupo $grupo'),
                                        ],
                                      ),
                                      if (idLine != null)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                              top: AppSpacing.xxs),
                                          child: Text(idLine,
                                              style: textTheme.bodyMedium),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            ValueListenableBuilder<bool>(
                              valueListenable: _screenSecurity.isCaptured,
                              builder: (context, isCaptured, _) {
                                if (isCaptured || _isPaused) {
                                  return _buildSecurityShieldBox();
                                }
                                if (_errorMessage != null ||
                                    _qrCodeData == null) {
                                  return _buildErrorOrOfflineBox();
                                }
                                return _buildQrBlock();
                              },
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              _instruccionesQr,
                              textAlign: TextAlign.center,
                              style: textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            PrimaryButton(
                              label: _isRegenerating
                                  ? 'Generando QR...'
                                  : 'Generar nuevo QR',
                              icon: Icons.qr_code_2,
                              expand: true,
                              loading: _isRegenerating,
                              onPressed: _regenerarQR,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  /// QR adaptativo: tamaño = min(70 % del ancho disponible, 320).
  Widget _buildQrBlock() {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    final urgente = _remainingSeconds <= 30;
    return LayoutBuilder(
      builder: (context, c) {
        final side = math.min(c.maxWidth * 0.7, 320.0);
        return Column(
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(
                  color: _qrExpirado ? scheme.error : scheme.outlineVariant,
                  width: 2,
                ),
              ),
              child: _qrExpirado
                  ? SizedBox(
                      width: side,
                      height: side,
                      child: Center(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.timer_off,
                                  color: scheme.error, size: 46),
                              const SizedBox(height: AppSpacing.xs),
                              Text('QR expirado',
                                  style: textTheme.titleMedium
                                      ?.copyWith(color: sem.onStatusText)),
                              const SizedBox(height: AppSpacing.xs),
                              SecondaryButton(
                                label: 'Generar nuevo',
                                onPressed: _regenerarQR,
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : Semantics(
                      label: 'Código QR vigente',
                      image: true,
                      child: QrImageView(
                        data: _qrCodeData!,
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
            const SizedBox(height: AppSpacing.md),
            Semantics(
              liveRegion: true,
              label: _vigenciaSemantica,
              excludeSemantics: true,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: urgente ? sem.faltaAccent : scheme.outlineVariant,
                  ),
                ),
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
                        'Vigencia: ${_formatDuration(_remainingSeconds)}',
                        style: textTheme.titleMedium
                            ?.copyWith(color: sem.onStatusText),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _badgeChip(String label) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }

  Widget _buildSecurityShieldBox() {
    final scheme = Theme.of(context).colorScheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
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
          Text(
            'QR oculto por seguridad',
            textAlign: TextAlign.center,
            style: textTheme.titleMedium?.copyWith(color: sem.onStatusText),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            _isPaused
                ? 'La vista se protegió al cambiar de aplicación.'
                : 'Se detectó grabación o transmisión de pantalla activa. Deténla para ver tu QR.',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorOrOfflineBox() {
    final scheme = Theme.of(context).colorScheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    final textTheme = Theme.of(context).textTheme;
    final isOffline = !_connectivity.isOnline.value;
    final accent = isOffline ? sem.pendiente : scheme.error;
    return Container(
      width: double.infinity,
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
            isOffline ? Icons.wifi_off_rounded : Icons.error_outline,
            color: accent,
            size: 46,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            isOffline
                ? 'Sin conexión para emitir QR dinámico'
                : 'No se pudo emitir el QR',
            textAlign: TextAlign.center,
            style: textTheme.titleMedium?.copyWith(color: sem.onStatusText),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            _errorMessage ??
                'Por seguridad, los códigos QR dinámicos no se guardan en caché offline. Tus asistencias, kárdex y citas guardadas siguen disponibles.',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          SecondaryButton(
            label: 'Reintentar',
            icon: Icons.refresh,
            onPressed: _isRegenerating ? null : _regenerarQR,
          ),
        ],
      ),
    );
  }
}

/// Pantalla para emitir y proyectar el QR dinámico de pase de lista por clase o reservación de salón.
class ClaseQrScreen extends StatefulWidget {
  final String claseId;
  final String nombreMateria;
  final String grupo;
  final String? reservacionId;

  const ClaseQrScreen({
    super.key,
    required this.claseId,
    required this.nombreMateria,
    required this.grupo,
    this.reservacionId,
  });

  @override
  State<ClaseQrScreen> createState() => _ClaseQrScreenState();
}

class _ClaseQrScreenState extends State<ClaseQrScreen> {
  final ApiService _apiService = ApiService();
  final ScreenSecurityService _screenSecurity = ScreenSecurityService();

  int _duracionMinutos = 30;
  int _usosMaximos = 60;
  bool _isGenerating = false;
  String? _qrCode;
  DateTime? _expiresAt;
  int _remainingSeconds = 0;
  String? _error;
  Timer? _timer;
  StreamSubscription<void>? _screenshotSub;

  @override
  void initState() {
    super.initState();
    _screenSecurity.acquire();
    _screenshotSub = _screenSecurity.onScreenshotAttempt.listen((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Captura detectada: se regenerará el QR de clase por seguridad.',
          ),
          backgroundColor: AppColors.dangerRed,
        ),
      );
      _generarQrClase();
    });
    _generarQrClase();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _screenshotSub?.cancel();
    _screenSecurity.release();
    super.dispose();
  }

  Future<void> _generarQrClase() async {
    if (_isGenerating) return;
    setState(() {
      _isGenerating = true;
      _error = null;
    });

    final res = await _apiService.generateClaseQr(
      claseId: widget.claseId,
      reservacionId: widget.reservacionId,
      usosMaximos: _usosMaximos,
      duracionMinutos: _duracionMinutos,
    );

    if (!mounted) return;

    if (res != null) {
      final code = (res['codigo'] ?? res['qr_codigo'] ?? res['id'])?.toString();
      final rawExp = res['expira_at'] ?? res['expiraAt'];
      final exp = rawExp != null
          ? DateTime.tryParse(rawExp.toString())?.toLocal()
          : null;
      final secs = exp != null
          ? exp.difference(DateTime.now()).inSeconds
          : _duracionMinutos * 60;

      if (code != null && code.isNotEmpty) {
        setState(() {
          _qrCode = code;
          _expiresAt = exp ?? DateTime.now().add(Duration(seconds: secs));
          _remainingSeconds = secs > 0 ? secs : _duracionMinutos * 60;
          _isGenerating = false;
        });
        _startTimer();
        return;
      }
    }

    setState(() {
      _isGenerating = false;
      _error =
          _apiService.lastError ?? 'No se pudo generar el QR de asistencia.';
    });
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      final left = _expiresAt != null
          ? _expiresAt!.difference(DateTime.now()).inSeconds
          : _remainingSeconds - 1;
      if (left <= 0) {
        t.cancel();
        setState(() => _remainingSeconds = 0);
      } else {
        setState(() => _remainingSeconds = left);
      }
    });
  }

  String _fmt(int s) {
    final c = s < 0 ? 0 : s;
    return '${(c ~/ 60).toString().padLeft(2, '0')}:${(c % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return SessionWrapper(
      child: Scaffold(
        backgroundColor: AppColors.primary,
        appBar: AppBar(
          backgroundColor: AppColors.primaryDark,
          foregroundColor: Colors.white,
          title: const Text('QR de Asistencia de Clase'),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                Text(
                  widget.nombreMateria,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: AppFontSize.bodyLarge,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Grupo ${widget.grupo}',
                  style: TextStyle(
                      color: Colors.grey[700],
                      fontSize: AppFontSize.bodyMedium),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        value: _duracionMinutos,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Duración',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: const [10, 15, 30, 60]
                            .map(
                              (m) => DropdownMenuItem(
                                value: m,
                                child: Text(
                                  '$m min',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _duracionMinutos = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        value: _usosMaximos,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Cupo máximo',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: const [30, 45, 60, 100]
                            .map(
                              (u) => DropdownMenuItem(
                                value: u,
                                child: Text(
                                  '$u alumnos',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _usosMaximos = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                ValueListenableBuilder<bool>(
                  valueListenable: _screenSecurity.isCaptured,
                  builder: (context, captured, _) {
                    if (captured) {
                      return Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSoftBlue,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Column(
                          children: [
                            Icon(
                              Icons.security,
                              color: AppColors.warning,
                              size: 46,
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Grabación de pantalla detectada. QR oculto.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      );
                    }
                    if (_isGenerating) {
                      return const Padding(
                        padding: EdgeInsets.all(40),
                        child: CircularProgressIndicator(),
                      );
                    }
                    if (_error != null || _qrCode == null) {
                      return Column(
                        children: [
                          const Icon(
                            Icons.error_outline,
                            color: AppColors.dangerRed,
                            size: 42,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _error ?? 'No fue posible generar el QR',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        QrImageView(
                          data: _qrCode!,
                          version: QrVersions.auto,
                          size: 230,
                          eyeStyle: const QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _remainingSeconds > 0
                              ? 'Tiempo restante: ${_fmt(_remainingSeconds)}'
                              : 'QR expirado',
                          style: TextStyle(
                            fontSize: AppFontSize.bodyLarge,
                            fontWeight: FontWeight.bold,
                            color: _remainingSeconds > 0
                                ? AppColors.primaryDark
                                : AppColors.dangerRed,
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isGenerating ? null : _generarQrClase,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Regenerar QR de Clase'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
