// Fase 5: guías de accesibilidad en Hoy y en la tabla de asistencia.
import 'dart:math' as math;

import 'package:acceso/navigation/shells/profesor_shell.dart';
import 'package:acceso/screens/asistencias_materias_screen.dart';
import 'package:acceso/service/session_service.dart';
import 'package:acceso/theme/app_semantic_colors.dart';
import 'package:acceso/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../responsive_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadRobotoFromSdk);
  setUp(setUpHarnessServices);
  tearDown(() {
    tearDownHarnessServices();
    SessionService().dispose();
  });

  Widget tabla({bool soloLectura = false}) => AsistenciasMateriasScreen(
        claseId: kClaseId,
        nombreMateria: 'Móviles',
        grupo: 'TI-401',
        soloLectura: soloLectura,
      );

  test('contraste WCAG de los colores de la tabla de asistencia', () {
    double lin(double c) => c <= 0.03928
        ? c / 12.92
        : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
    double lum(Color c) =>
        0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b);
    double ratio(Color a, Color b) {
      final x = lum(a), y = lum(b);
      return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
    }

    final theme = AppTheme.light();
    final sem = AppSemanticColors.light;
    final scheme = theme.colorScheme;
    // Letra de la insignia (onStatusText) sobre su fondo (surface).
    expect(ratio(sem.onStatusText, scheme.surface), greaterThanOrEqualTo(4.5));
    // Texto de la leyenda y notas sobre el fondo de la leyenda.
    expect(ratio(scheme.onSurface, scheme.surfaceContainerLow),
        greaterThanOrEqualTo(4.5));
    // Texto del selector de fechas (seleccionada y no seleccionada).
    expect(ratio(scheme.onPrimary, scheme.primary), greaterThanOrEqualTo(4.5));
    expect(ratio(scheme.primary, scheme.surfaceContainer),
        greaterThanOrEqualTo(4.5));
  });

  final casos = <String, Widget Function()>{
    'Hoy': () =>
        const ProfesorShell(userId: kProfesorId, nombre: 'Ana Estrada'),
    'Tabla (profesor)': () => tabla(),
    'Tabla (solo consulta)': () => tabla(soloLectura: true),
  };

  casos.forEach((nombre, build) {
    for (final (size, scale) in [
      (const Size(360, 800), 1.0),
      (const Size(360, 800), 2.0),
      (const Size(1280, 800), 1.0),
    ]) {
      testWidgets('$nombre ${sizeLabel(size)} x$scale', (tester) async {
        final handle = tester.ensureSemantics();
        applyViewConfig(tester, size, scale);
        addTearDown(() => resetViewConfig(tester));
        await tester.pumpWidget(harnessApp(build()));
        await pumpFrames(tester);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        // textContrastGuideline da falsos positivos con texto de 12-14 px en
        // posiciones fraccionarias (p. ej. la letra F #003366 sobre blanco mide
        // 4.23 aunque el contraste real es 12:1); en la tabla se valida por
        // cálculo WCAG (ver más abajo) y en Hoy con la guía de Flutter.
        if (nombre == 'Hoy') {
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }
        await unmountTree(tester);
        handle.dispose();
      });
    }
  });
}
