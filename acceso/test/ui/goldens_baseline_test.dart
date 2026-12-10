// Fase 0 (DEV-02): goldens de línea base de los roles que NO se rediseñan.
//
// Sirven para detectar cambios no deseados del tema global durante el
// rediseño de Alumno/Profesor/Tutor. 360x800, escala de texto 1.0.
//
// Fuente: Ahem (la de flutter_test por defecto; NO se carga Roboto aquí).
// Los iconos Material sí se rasterizan con su fuente real.
//
// Regenerar (solo este archivo):
//   flutter test --update-goldens test/ui/goldens_baseline_test.dart
//
// Nota: varias pantallas muestran la fecha de hoy (DateTime.now()). Con Ahem
// cada carácter mide lo mismo, así que solo cambia el ancho del texto de la
// fecha. Por eso el comparador tolera hasta 0.1 % de píxeles distintos (y reporta el % exacto en cada comparación con "GOLDEN-DIFF"); un
// cambio de tema (colores, AppBar, tipografía, espaciados) supera ese umbral.
import 'dart:typed_data';

import 'package:acceso/screens/admin_panel_screen.dart';
import 'package:acceso/screens/admin_screen.dart';
import 'package:acceso/screens/noticias_screen.dart';
import 'package:acceso/screens/psicologia_screens.dart';
import 'package:acceso/screens/seguridad_screen.dart';
import 'package:acceso/screens/sin_acceso_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'responsive_harness.dart';

const double kGoldenTolerance =
    0.001; // 0.1 % // fracción de píxeles distintos permitida

class _TolerantComparator extends LocalFileComparator {
  _TolerantComparator(super.testFile);

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    // Reporta el % exacto de pÃ­xeles distintos en cada comparación.
    debugPrint(
        'GOLDEN-DIFF ${golden.pathSegments.last}: ${(result.diffPercent * 100).toStringAsFixed(4)} %');
    if (result.passed || result.diffPercent <= kGoldenTolerance) return true;
    final error = await generateFailureOutput(result, golden, basedir);
    throw FlutterError(error);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late GoldenFileComparator originalComparator;

  setUpAll(() {
    originalComparator = goldenFileComparator;
    final base = (goldenFileComparator as LocalFileComparator).basedir;
    goldenFileComparator =
        _TolerantComparator(Uri.parse('${base}goldens_baseline_test.dart'));
  });
  tearDownAll(() => goldenFileComparator = originalComparator);

  setUp(() {
    harnessNoticiasVacias = true;
    setUpHarnessServices();
  });
  tearDown(() {
    harnessNoticiasVacias = false;
    tearDownHarnessServices();
  });

  final casos = <String, Widget Function()>{
    'admin_inicio': () =>
        const AdminScreen(userId: 'admin-1', nombre: 'Administrador General'),
    'administrativo_inicio': () =>
        const AdminPanelScreen(userId: 'advo-1', nombre: 'María López'),
    'seguridad_inicio': () =>
        const SeguridadScreen(userId: 'seg-1', nombre: 'Guardia de Turno'),
    'marketing_inicio': () => const MarketingDashboardScreen(
        userId: 'mkt-1', nombre: 'Equipo de Marketing'),
    'psicologo_inicio': () => const PsicologoDashboardScreen(
        userId: 'psi-1', nombre: 'Dra. Ana Ruiz'),
    'sin_acceso': () =>
        const SinAccesoScreen(userId: 'u-1', nombre: 'Usuario', rol: ''),
  };

  casos.forEach((nombre, build) {
    testWidgets('golden línea base: $nombre (360x800 x1.0)', (tester) async {
      applyViewConfig(tester, const Size(360, 800), 1.0);
      addTearDown(() => resetViewConfig(tester));

      // Los desbordes actuales (p. ej. Seguridad con Ahem) no deben impedir
      // fijar la imagen de referencia.
      await runIgnoringFlutterErrors(() async {
        await tester.pumpWidget(harnessApp(build()));
        await pumpFrames(tester);
      });
      // La comparación va FUERA del wrapper: un fallo de golden debe fallar.
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/baseline/$nombre.png'),
      );
      await runIgnoringFlutterErrors(() => unmountTree(tester));
    });
  });
}
