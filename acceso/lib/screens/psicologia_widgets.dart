import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../service/api_result.dart';
import '../service/psicologia_slots.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/date_format.dart';
import '../ui/window_size_class.dart';

/// Mensaje claro para el resultado de agendar (409 traslape / 422 datos inválidos).
String mensajeAgendarCita(ApiResult<dynamic> r) {
  if (r.isConflict) {
    final m = (r.message ?? '').trim();
    return m.isNotEmpty
        ? m
        : 'Ese horario ya no está disponible (se traslapa con otra cita). Elige otra franja.';
  }
  if (r.isUnprocessable) {
    final m = (r.message ?? '').trim();
    return m.isNotEmpty
        ? m
        : 'No se puede agendar con esos datos (por ejemplo, una fecha u hora ya pasada).';
  }
  return r.userMessage;
}

/// Mensaje claro para el resultado de crear un bloque de disponibilidad.
String mensajeCrearBloque(ApiResult<dynamic> r) {
  if (r.isConflict) {
    final m = (r.message ?? '').trim();
    return m.isNotEmpty
        ? m
        : 'Ese horario se traslapa con otro bloque que ya registraste.';
  }
  if (r.isUnprocessable) {
    final m = (r.message ?? '').trim();
    return m.isNotEmpty ? m : 'Revisa el día y las horas del bloque.';
  }
  return r.userMessage;
}

const List<String> _diasCortos = [
  'lun',
  'mar',
  'mié',
  'jue',
  'vie',
  'sáb',
  'dom',
];
const List<String> _mesesCortosPsi = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

/// "jue" para un jueves.
String diaCorto(DateTime d) => _diasCortos[d.weekday - 1];

/// "dic" para diciembre.
String mesCorto(DateTime d) => _mesesCortosPsi[d.month - 1];

/// "hoy", "mañana" o null según la distancia a [ahora] (en días de calendario).
String? etiquetaRelativa(DateTime d, DateTime ahora) {
  final a = DateTime(d.year, d.month, d.day);
  final b = DateTime(ahora.year, ahora.month, ahora.day);
  final dias = a.difference(b).inDays;
  if (dias == 0) return 'Hoy';
  if (dias == 1) return 'Mañana';
  return null;
}

/// "Hoy · jueves 10 de diciembre", "Mañana · viernes 11 de diciembre" o
/// "Jueves 17 de diciembre".
String encabezadoDia(DateTime d, DateTime ahora) {
  final rel = etiquetaRelativa(d, ahora);
  return rel == null ? fechaConDiaCap(d) : '$rel · ${fechaConDia(d)}';
}

/// Avatar con las iniciales del psicólogo (sin foto: no depende de la red).
class PsicologoAvatar extends StatelessWidget {
  const PsicologoAvatar({
    super.key,
    required this.nombre,
    this.radius = 24,
    this.invertido = false,
  });

  final String nombre;
  final double radius;

  /// Colores invertidos para usarlo sobre un fondo primario.
  final bool invertido;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: radius,
        backgroundColor: invertido ? scheme.onPrimary : scheme.primary,
        foregroundColor: invertido ? scheme.primary : scheme.onPrimary,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Text(
            inicialesDe(nombre),
            style: TextStyle(
              fontSize: radius * 0.7,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

/// Fila "ícono + etiqueta + valor" para resúmenes y detalles.
class DatoFila extends StatelessWidget {
  const DatoFila({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.color,
  });

  final IconData icon;
  final String label;
  final String value;

  /// Color del texto (por defecto, el del tema).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final secundario = color?.withValues(alpha: 0.8) ?? scheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color ?? scheme.secondary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: t.bodySmall?.copyWith(color: secundario)),
                Text(value, style: t.bodyLarge?.copyWith(color: color)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lista desplazable centrada (ancho máximo de contenido) con pull-to-refresh.
class ListaCentrada extends StatelessWidget {
  const ListaCentrada({
    super.key,
    required this.children,
    this.onRefresh,
    this.controller,
  });

  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final p = math.max(
      AppSpacing.md,
      switch (WindowSizeClass.of(context)) {
        WindowSizeClass.compact => AppSpacing.md,
        WindowSizeClass.medium => AppSpacing.lg,
        _ => AppSpacing.xl,
      },
    );
    final lista = ListView(
      controller: controller,
      padding: EdgeInsets.all(p),
      physics: const AlwaysScrollableScrollPhysics(),
      children: children,
    );
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppLayout.maxContentWidth),
        child: onRefresh == null
            ? lista
            : RefreshIndicator(onRefresh: onRefresh!, child: lista),
      ),
    );
  }
}

/// Color de éxito/error para SnackBars según el tema.
extension PsicologiaSnack on BuildContext {
  void avisar(String mensaje, {bool error = false}) {
    final scheme = Theme.of(this).colorScheme;
    final sem = Theme.of(this).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    ScaffoldMessenger.of(this).showSnackBar(
      SnackBar(
        content: Text(
          mensaje,
          style: TextStyle(color: error ? scheme.onError : scheme.onPrimary),
        ),
        backgroundColor: error ? scheme.error : sem.aprobado,
      ),
    );
  }
}
