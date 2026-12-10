@Tags(['goldens-antes'])
library;

// Fase 0 (DEV-02): goldens "antes" de los inicios de Alumno, Profesor y Tutor.
//
// SOLO referencia visual del estado previo al rediseño. Estas pruebas NO
// corren por defecto (tag `goldens-antes` con skip en dart_test.yaml), así que
// nunca fallarán cuando el rediseño cambie esas pantallas.
//
// Generar/regenerar las imágenes en test/ui/goldens/antes/:
//   flutter test --run-skipped --tags goldens-antes --update-goldens test/ui/goldens_antes_test.dart
//
// Fuente: Ahem (por defecto de flutter_test). 360x800, escala 1.0.
// Las imágenes llevan la fecha del día de generación (DateTime.now() en las
// pantallas); es irrelevante porque son solo referencia visual.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'responsive_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(setUpHarnessServices);
  tearDown(tearDownHarnessServices);

  final screens = harnessScreens();
  final casos = <String, HarnessScreen>{
    'alumno_inicio': screens[0],
    'profesor_inicio': screens[1],
    'tutor_inicio': screens[2],
  };

  casos.forEach((nombre, screen) {
    testWidgets('golden antes: $nombre (360x800 x1.0)', (tester) async {
      applyViewConfig(tester, const Size(360, 800), 1.0);
      addTearDown(() => resetViewConfig(tester));

      // Se registran los desbordes actuales sin fallar (ver baseline_report.md).
      await runIgnoringFlutterErrors(() async {
        await tester.pumpWidget(harnessApp(screen.build()));
        await pumpFrames(tester);
      });
      // La comparación va FUERA del wrapper: un fallo de golden debe fallar.
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/antes/$nombre.png'),
      );
      await runIgnoringFlutterErrors(() => unmountTree(tester));
    });
  });
}
