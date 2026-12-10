// Fase 1 (DEV-03): pruebas del tema central.
import 'dart:math' as math;

import 'package:acceso/theme/app_colors.dart';
import 'package:acceso/theme/app_semantic_colors.dart';
import 'package:acceso/theme/app_spacing.dart';
import 'package:acceso/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _lin(double c) =>
    c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

/// Luminancia relativa WCAG 2.x.
double luminance(Color c) =>
    0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b);

/// Razón de contraste WCAG (el color con alfa se compone sobre [over]).
double contrast(Color fg, Color bg, {Color over = Colors.white}) {
  Color flat(Color c, Color b) => Color.alphaBlend(c, b);
  final b = flat(bg, over);
  final f = flat(fg, b);
  final l1 = luminance(f), l2 = luminance(b);
  final hi = math.max(l1, l2), lo = math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  final theme = AppTheme.light();
  final cs = theme.colorScheme;

  test('roles de color fijados (paleta AppColors intacta)', () {
    expect(cs.primary, AppColors.primaryDark);
    expect(cs.primary, const Color(0xFF003366));
    expect(cs.onPrimary, Colors.white);
    expect(cs.secondary, const Color(0xFF004C8C));
    expect(cs.tertiary, const Color(0xFF1976D2));
    expect(cs.error, const Color(0xFFE53935));
    expect(cs.surface, Colors.white);
    expect(cs.surfaceContainerLowest, Colors.white);
    expect(cs.surfaceContainerLow, const Color(0xFFF5F5F5));
    expect(cs.surfaceContainer, const Color(0xFFF0F4F8));
    expect(cs.surfaceContainerHigh, const Color(0xFFE8E8E8));
    expect(theme.useMaterial3, isTrue);
  });

  test('TextTheme con la escala M3 acordada', () {
    final t = theme.textTheme;
    expect(t.displaySmall!.fontSize, 36);
    expect(t.headlineSmall!.fontSize, 24);
    expect(t.titleLarge!.fontSize, 22);
    expect(t.titleMedium!.fontSize, 16);
    expect(t.titleMedium!.fontWeight, FontWeight.w600);
    expect(t.bodyLarge!.fontSize, 16);
    expect(t.bodyMedium!.fontSize, 14);
    expect(t.labelLarge!.fontSize, 14);
    expect(t.labelLarge!.fontWeight, FontWeight.w600);
    expect(t.bodySmall!.fontSize, 12);
    expect(t.labelSmall!.fontSize, 11);
    expect(t.bodyMedium!.fontFamily, 'Roboto');
  });

  test('temas de componentes', () {
    expect(theme.appBarTheme.backgroundColor, AppColors.primaryDark);
    expect(theme.appBarTheme.foregroundColor, Colors.white);
    final card = theme.cardTheme.shape as RoundedRectangleBorder;
    expect(card.borderRadius, BorderRadius.circular(16));
    final btn = theme.filledButtonTheme.style!;
    expect(btn.minimumSize!.resolve({})!.height, 48);
    expect(
        theme.outlinedButtonTheme.style!.minimumSize!.resolve({})!.height, 48);
    expect(theme.textButtonTheme.style!.minimumSize!.resolve({})!.height, 48);
    final input = theme.inputDecorationTheme.border as OutlineInputBorder;
    expect(input.borderRadius, BorderRadius.circular(12));
    expect((theme.chipTheme.shape as RoundedRectangleBorder).borderRadius,
        BorderRadius.circular(8));
    final sheet = theme.bottomSheetTheme.shape as RoundedRectangleBorder;
    expect(sheet.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(28)));
    expect(AppLayout.maxContentWidth, 840);
    expect(AppLayout.maxFormWidth, 560);
  });

  testWidgets('extensión semántica accesible vía Theme.of(context)',
      (tester) async {
    late AppSemanticColors sem;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Builder(builder: (context) {
        sem = Theme.of(context).extension<AppSemanticColors>()!;
        return const SizedBox();
      }),
    ));
    expect(sem.presenteText, const Color(0xFF1B7A3E));
    expect(sem.presenteFill, AppColors.success.withValues(alpha: 0.14));
    expect(sem.retardoAccent, const Color(0xFFFF9800));
    expect(sem.faltaAccent, const Color(0xFFE53935));
    expect(sem.onStatusText, const Color(0xFF003366));
    expect(sem.justificado, const Color(0xFF1976D2));
    expect(sem.pendiente, const Color(0xFFFF9800));
    expect(sem.aprobado, const Color(0xFF1B7A3E));
    expect(sem.rechazado, const Color(0xFFE53935));
    expect(sem.badge, const Color(0xFFFFC107));
    expect(sem.badgeAlt, const Color(0xFFFFB800));
  });

  group('contraste WCAG >= 4.5:1 en pares de texto', () {
    final sem = AppSemanticColors.light;
    final pares = <String, (Color, Color, Color)>{
      // nombre: (texto, fondo, base bajo el fondo si tiene alfa)
      'onPrimary sobre primary': (cs.onPrimary, cs.primary, Colors.white),
      'texto AppBar sobre #003366': (
        Colors.white,
        AppColors.primaryDark,
        Colors.white
      ),
      'onSurface sobre surface': (cs.onSurface, cs.surface, Colors.white),
      'primary sobre surfaceContainer': (
        cs.primary,
        cs.surfaceContainer,
        Colors.white
      ),
      'presente (texto) sobre blanco': (
        sem.presenteText,
        Colors.white,
        Colors.white
      ),
      'presente (texto) sobre relleno 14 %': (
        sem.presenteText,
        sem.presenteFill,
        Colors.white
      ),
      'retardo (texto #003366) sobre blanco': (
        sem.onStatusText,
        Colors.white,
        Colors.white
      ),
      'falta (texto #003366) sobre blanco': (
        sem.onStatusText,
        Colors.white,
        Colors.white
      ),
      'aprobado (texto) sobre blanco': (
        sem.aprobado,
        Colors.white,
        Colors.white
      ),
      'insignia dorada sobre #003366': (
        sem.badge,
        AppColors.primaryDark,
        Colors.white
      ),
      'insignia ámbar sobre #003366': (
        sem.badgeAlt,
        AppColors.primaryDark,
        Colors.white
      ),
      'texto #003366 sobre surfaceContainerLow': (
        AppColors.primaryDark,
        cs.surfaceContainerLow,
        Colors.white
      ),
    };
    pares.forEach((nombre, p) {
      test(nombre, () {
        final r = contrast(p.$1, p.$2, over: p.$3);
        expect(r, greaterThanOrEqualTo(4.5), reason: '$nombre = $r');
      });
    });

    test('los acentos naranja/rojo NO sirven como texto (solo ícono/borde)',
        () {
      // Documenta por qué el texto de retardo/falta usa #003366.
      expect(contrast(sem.retardoAccent, Colors.white), lessThan(4.5));
    });
  });
}
