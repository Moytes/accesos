import 'package:flutter/material.dart';
import '../theme/app_spacing.dart';
import 'window_size_class.dart';

/// Tarjeta de indicador (valor + etiqueta + ícono). Si hay [onTap] es tocable.
class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.color,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final accent = color ?? scheme.secondary;
    return Semantics(
      container: true,
      button: onTap != null,
      label: '$label: $value',
      excludeSemantics: true,
      onTap: onTap,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: accent, size: 24),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  value,
                  style: t.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  label,
                  style: t.bodyMedium?.copyWith(color: scheme.onSurface),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Cuadrícula de [KpiCard]: 2 columnas en compact, 3 en medium, 4 desde expanded.
class KpiGrid extends StatelessWidget {
  const KpiGrid(
      {super.key, required this.children, this.spacing = AppSpacing.sm});

  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final cols = switch (WindowSizeClass.of(context)) {
      WindowSizeClass.compact => 2,
      WindowSizeClass.medium => 3,
      _ => 4,
    };
    return LayoutBuilder(builder: (context, c) {
      final w = (c.maxWidth - spacing * (cols - 1)) / cols;
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [for (final k in children) SizedBox(width: w, child: k)],
      );
    });
  }
}
