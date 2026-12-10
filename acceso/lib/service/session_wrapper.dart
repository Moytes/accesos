import 'package:flutter/material.dart';
import '../screens/login_screen.dart';
import '../theme/app_colors.dart';
import '../widgets/common_widgets.dart';
import 'session_service.dart';

class SessionWrapper extends StatefulWidget {
  final Widget child;

  /// Distancia del banner offline al borde inferior (por defecto 12).
  /// RoleShell lo eleva para quedar sobre la NavigationBar.
  final double bannerBottomOffset;

  const SessionWrapper({
    super.key,
    required this.child,
    this.bannerBottomOffset = 12,
  });

  @override
  State<SessionWrapper> createState() => _SessionWrapperState();
}

class _SessionWrapperState extends State<SessionWrapper>
    with WidgetsBindingObserver {
  final SessionService _sessionService = SessionService();
  bool _expiredDialogVisible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sessionService.initialize(_handleSessionExpired);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _sessionService.recordActivity();
    }
  }

  void _handleSessionExpired() {
    if (!mounted || _expiredDialogVisible) return;
    _expiredDialogVisible = true;
    _sessionService.endSession(preserveQueue: true);

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text(
          'Sesión Expirada',
          style: TextStyle(
            color: AppColors.primaryDark,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: const Text(
          'Tu sesión ha expirado por inactividad. Por favor, inicia sesión nuevamente.',
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _navigateToLogin();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryDark,
              foregroundColor: Colors.white,
            ),
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );
  }

  void _navigateToLogin() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Listener (no GestureDetector): registra actividad con cualquier toque sin
    // crear un nodo semántico "tap" sin etiqueta que cubra toda la pantalla.
    return Listener(
      onPointerDown: (_) => _sessionService.recordActivity(),
      behavior: HitTestBehavior.translucent,
      child: Stack(
        children: [
          widget.child,
          Positioned(
            left: 16,
            right: 16,
            bottom: widget.bannerBottomOffset,
            child: const SafeArea(
              top: false,
              child: Center(
                child: OfflineStatusBanner(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
