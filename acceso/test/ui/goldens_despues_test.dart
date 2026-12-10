@Tags(['goldens-despues'])
library;

// Goldens "después" del rediseño (por fase). Referencia visual, no corren por
// defecto (tag `goldens-despues` con skip en dart_test.yaml).
//
// Fase 4: Inicio del Alumno; Fase 5: Inicio del Profesor; Fase 6: Inicio del Tutor, a 360x800 y 1024x768 (escala 1.0, fuente Ahem).
//   flutter test --run-skipped --tags goldens-despues --update-goldens test/ui/goldens_despues_test.dart
// Las imágenes llevan la fecha del día de generación.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'responsive_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(setUpHarnessServices);
  tearDown(tearDownHarnessServices);

  final pantallas = harnessScreens();
  final casos = <String, HarnessScreen>{
    'alumno_inicio': pantallas[0], // Inicio Alumno (Fase 4)
    'profesor_inicio': pantallas[1], // Inicio Profesor (Fase 5)
    'tutor_inicio': pantallas[2], // Inicio Tutor (Fase 6)
  };

  casos.forEach((nombre, pantalla) {
    for (final (sufijo, size) in [
      ('360x800', const Size(360, 800)),
      ('1024x768', const Size(1024, 768)),
    ]) {
      testWidgets('golden después: $nombre ($sufijo x1.0)', (tester) async {
        applyViewConfig(tester, size, 1.0);
        addTearDown(() => resetViewConfig(tester));
        await runIgnoringFlutterErrors(() async {
          await tester.pumpWidget(harnessApp(pantalla.build()));
          await pumpFrames(tester);
        });
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/despues/${nombre}_$sufijo.png'),
        );
        await runIgnoringFlutterErrors(() => unmountTree(tester));
      });
    }
  });
}
