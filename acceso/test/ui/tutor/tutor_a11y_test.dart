// Fase 6: accesibilidad en el Inicio del tutor y en su bandeja de justificantes.
import 'package:acceso/navigation/shells/tutor_shell.dart';
import 'package:acceso/screens/justificantes_tutor_screen.dart';
import 'package:acceso/service/session_service.dart';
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

  final casos = <String, Widget Function()>{
    'Inicio del tutor': () =>
        const TutorShell(userId: kTutorId, nombre: 'Roberto Sánchez'),
    'Bandeja de justificantes': () =>
        const JustificantesTutorScreen(tutorId: kTutorId),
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
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await unmountTree(tester);
        handle.dispose();
      });
    }
  });
}
