// Fase 0 (DEV-01): línea base de desbordes + test estricto (desactivado).
//
//  1) "Línea base": recorre pantallas x tamaños x escalas, NO falla por
//     overflow; escribe test/ui/baseline_report.md.
//  2) "Estricto": exige cero overflows. Está en skip hasta las fases del
//     rediseño; activarlo quitando `skip` (o ejecutando con --run-skipped
//     --tags responsive-strict).
import 'package:flutter_test/flutter_test.dart';

import 'responsive_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadRobotoFromSdk);
  setUp(setUpHarnessServices);
  tearDown(tearDownHarnessServices);

  testWidgets(
    'línea base: documenta desbordes actuales y genera baseline_report.md',
    (tester) async {
      final all = <ComboResult>[];
      for (final screen in harnessScreens()) {
        for (final size in kHarnessSizes) {
          for (final scale in kHarnessScales) {
            // Cada combinación parte de servicios limpios (caché en memoria).
            setUpHarnessServices();
            final r = await probeScreen(tester, screen, size, scale);
            all.add(ComboResult(screen, size, scale, r));
          }
        }
      }
      writeReport('test/ui/baseline_report.md', buildBaselineReport(all));

      // Sanidad del harness: se ejecutaron todas las combinaciones.
      expect(
        all.length,
        harnessScreens().length * kHarnessSizes.length * kHarnessScales.length,
      );
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );

  group('estricto: cero overflows (se activa en fases posteriores)', () {
    for (final screen in harnessScreens()) {
      for (final size in kHarnessSizes) {
        for (final scale in kHarnessScales) {
          testWidgets(
            '${screen.id} @ ${sizeLabel(size)} x${scaleLabel(scale)}',
            (tester) async {
              final r = await probeScreen(tester, screen, size, scale);
              expect(
                r.overflows,
                isEmpty,
                reason: r.overflows.map((f) => f.toString()).join('\n'),
              );
            },
            // Alumno: modo estricto ACTIVO desde la Fase 4; Profesor y Tutor se
            // activan en sus fases (siguen con el tag responsive-strict).
            skip: screen.rol != 'alumno',
            tags:
                screen.rol == 'alumno' ? const [] : const ['responsive-strict'],
          );
        }
      }
    }
  });
}
