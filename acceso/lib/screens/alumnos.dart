import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_font_sizes.dart';
import '../navigation/shells/alumno_shell.dart';
import '../service/session_service.dart';
import 'asistencia_materia.dart';

/// Inicio del Alumno. Conserva su nombre y parámetros públicos; delega en
/// [AlumnoShell] (Inicio · Asistencia · Justificantes · Avisos · Más).
class AsistenciasScreen extends StatelessWidget {
  final String userId;
  final String? nombre;

  const AsistenciasScreen({
    Key? key,
    required this.userId,
    this.nombre,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) =>
      AlumnoShell(userId: userId, nombre: nombre);
}

// ─── ASISTENCIA ITEM ──────────────────────────────────────────────────
class AsistenciaItem extends StatelessWidget {
  final String userId;
  final String materia;
  final String claseId;
  final String porcentaje;
  final bool isLast;
  final String grupo;
  final String? docente;

  const AsistenciaItem({
    Key? key,
    required this.userId,
    required this.materia,
    required this.claseId,
    required this.porcentaje,
    this.isLast = false,
    required this.grupo,
    this.docente,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final porcentajeNum = int.tryParse(porcentaje.replaceAll('%', '')) ?? 0;

    return Column(
      children: [
        InkWell(
          onTap: () {
            // Registrar actividad al navegar
            SessionService().recordActivity();

            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => AsistenciaMateriaScreen(
                  userId: userId,
                  claseId: claseId,
                  materiaNombre: materia,
                  porcentaje: porcentajeNum,
                  grupo: grupo,
                  docente: docente,
                ),
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    materia,
                    style: const TextStyle(
                      fontSize: AppFontSize.bodyLarge,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryDark,
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Asistencias',
                      style: TextStyle(
                        fontSize: AppFontSize.labelSmall,
                        color: Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      porcentaje,
                      style: const TextStyle(
                        fontSize: AppFontSize.bodyLarge,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (!isLast)
          Divider(
            color: Colors.grey[300],
            thickness: 1,
            height: 1,
          ),
      ],
    );
  }
}
