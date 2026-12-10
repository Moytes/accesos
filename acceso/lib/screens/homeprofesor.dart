import 'package:flutter/material.dart';
import '../navigation/shells/profesor_shell.dart';

/// Inicio del Profesor. Conserva su nombre y parámetros públicos; delega en
/// [ProfesorShell] (Hoy · Clases · Justificantes · Avisos · Más).
class ProfessorDashboard extends StatelessWidget {
  final String userId;
  final String? nombre;
  final String? rol;

  const ProfessorDashboard({
    Key? key,
    required this.userId,
    this.nombre,
    this.rol,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) =>
      ProfesorShell(userId: userId, nombre: nombre);
}
