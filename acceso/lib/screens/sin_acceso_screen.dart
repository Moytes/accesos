import 'package:flutter/material.dart';
import '../service/api_service.dart';
import '../service/session_service.dart';
import '../theme/app_colors.dart';

/// Pantalla de "Sin acceso" para usuarios sin rol o con un rol desconocido (DEV-11).
/// No asume ningún rol por defecto: solo permite cerrar la sesión.
class SinAccesoScreen extends StatefulWidget {
  final String? userId;
  final String? nombre;
  final String? rol;

  const SinAccesoScreen({super.key, this.userId, this.nombre, this.rol});

  @override
  State<SinAccesoScreen> createState() => _SinAccesoScreenState();
}

class _SinAccesoScreenState extends State<SinAccesoScreen> {
  bool _cerrando = false;

  Future<void> _cerrarSesion() async {
    setState(() => _cerrando = true);
    final uid = widget.userId ?? SessionService().userId ?? '';
    await ApiService().logout(uid);
    await SessionService().endSession();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final rol = (widget.rol ?? '').trim();
    final detalle = rol.isEmpty
        ? 'Tu cuenta no tiene un rol asignado.'
        : 'Tu rol "$rol" no tiene una pantalla disponible en la aplicación.';
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.surfaceGray,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.lock_outline,
                    size: 72,
                    color: AppColors.primaryDark,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Sin acceso',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '$detalle\nContacta a la administración para que te asignen un rol.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15, color: Colors.grey[700]),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _cerrando ? null : _cerrarSesion,
                    icon: _cerrando
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.logout),
                    label: const Text('Cerrar sesión'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryDark,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
