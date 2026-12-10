import 'package:flutter/material.dart';
import '../navigation/shells/tutor_shell.dart';

/// Inicio del Tutor. Conserva su nombre y parámetros públicos; delega en
/// [TutorShell] (Inicio · Grupos · Justificantes · Más). Solo lectura de
/// asistencia: sin Psicología ni QR.
class TutorScreen extends StatelessWidget {
  final String userId;
  final String? nombre;

  const TutorScreen({
    Key? key,
    required this.userId,
    this.nombre,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) =>
      TutorShell(userId: userId, nombre: nombre);
}
