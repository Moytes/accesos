import 'package:flutter/material.dart';
import '../theme/app_spacing.dart';
import 'window_size_class.dart';

/// Centra el contenido con ancho máximo (840 contenido / 560 formularios) y
/// padding adaptativo (16 compact, 24 medium, 32 expanded+).
class ContentFrame extends StatelessWidget {
  const ContentFrame({
    super.key,
    required this.child,
    this.form = false,
    this.maxWidth,
    this.padding,
  });

  final Widget child;

  /// Usa el ancho máximo de formularios (560).
  final bool form;
  final double? maxWidth;

  /// Sustituye al padding adaptativo.
  final EdgeInsetsGeometry? padding;

  static double adaptivePadding(WindowSizeClass c) => switch (c) {
        WindowSizeClass.compact => AppSpacing.md,
        WindowSizeClass.medium => AppSpacing.lg,
        _ => AppSpacing.xl,
      };

  @override
  Widget build(BuildContext context) {
    final p = adaptivePadding(WindowSizeClass.of(context));
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth ??
              (form ? AppLayout.maxFormWidth : AppLayout.maxContentWidth),
        ),
        child: Padding(padding: padding ?? EdgeInsets.all(p), child: child),
      ),
    );
  }
}
