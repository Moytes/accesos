// Fase 4: guías de accesibilidad en Inicio y QR del Alumno.
import 'package:acceso/navigation/shells/alumno_shell.dart';
import 'package:acceso/screens/qralumnos.dart';
import 'package:acceso/service/session_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../responsive_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadRobotoFromSdk);
  setUp(setUpHarnessServices);
  tearDown(() {
    tearDownHarnessServices();
    SessionService().dispose();
  });

  final casos = <String, Widget Function()>{
    'Inicio': () => const AlumnoShell(userId: kAlumnoId, nombre: 'María López'),
    'Asistencia': () => const AlumnoShell(
        userId: kAlumnoId, nombre: 'María López', initialIndex: 1),
    'QR': () => const QRScreen(userId: kAlumnoId),
  };

  casos.forEach((nombre, build) {
    for (final (size, scale) in [
      (const Size(360, 800), 1.0),
      (const Size(360, 800), 2.0),
      (const Size(1024, 768), 1.0),
    ]) {
      testWidgets('$nombre ${sizeLabel(size)} x$scale', (tester) async {
        final handle = tester.ensureSemantics();
        applyViewConfig(tester, size, scale);
        addTearDown(() => resetViewConfig(tester));
        await tester.pumpWidget(harnessApp(build()));
        await pumpFrames(tester);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await unmountTree(tester);
        handle.dispose();
      });
    }
  });

  testWidgets(
      'QR: tamaño adaptativo min(70 % del ancho, 320) y cuenta regresiva',
      (tester) async {
    final handle = tester.ensureSemantics();
    for (final (ancho, esperado) in [(360.0, null), (1024.0, 320.0)]) {
      applyViewConfig(tester, Size(ancho, 800), 1.0);
      await tester.pumpWidget(harnessApp(const QRScreen(userId: kAlumnoId)));
      await pumpFrames(tester);
      final qr = find.byType(QrImageView);
      expect(qr, findsOneWidget);
      final lado = tester.getSize(qr).width;
      // lado = min(70 % del ancho interior, 320): nunca mayor a 320.
      expect(lado, lessThanOrEqualTo(320));
      if (esperado == null) {
        expect(lado, lessThan(ancho * 0.7));
      } else {
        expect(lado,
            greaterThan(280)); // limitado por el ancho del formulario (560)
      }
      expect(find.bySemanticsLabel(RegExp('Vigencia: \\d+ minutos|Quedan')),
          findsOneWidget);
      expect(find.text('QR para pase de lista'), findsOneWidget);
      expect(find.textContaining('acceder al campus'), findsNothing);
      await unmountTree(tester);
    }
    resetViewConfig(tester);
    handle.dispose();
  });
}
