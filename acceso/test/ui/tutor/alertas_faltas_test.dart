// Alertas de faltas del Tutor: tarjeta en el Inicio, "Ver todos" con filtro por
// grupo y apertura de la ficha de solo lectura. Estados con AsyncView.
import 'dart:convert';

import 'package:acceso/models/alumno_riesgo.dart';
import 'package:acceso/navigation/shells/tutor_shell.dart';
import 'package:acceso/screens/alumnos_riesgo_screen.dart';
import 'package:acceso/screens/ficha_alumno_lectura_screen.dart';
import 'package:acceso/service/api_client.dart';
import 'package:acceso/service/session_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../responsive_harness.dart';

late List<String> _urls;

void _mocks({http.Response Function(http.Request)? alertas}) {
  _urls = [];
  ApiClient().configureForTest(
    token: 't',
    httpClient: MockClient((req) async {
      _urls.add('${req.method} ${req.url.path}?${req.url.query}');
      final path = req.url.path.replaceFirst(RegExp(r'^.*?/api'), '');
      if (alertas != null &&
          RegExp(r'^/academico/tutores/[^/]+/alertas-faltas$').hasMatch(path)) {
        return alertas(req);
      }
      return harnessHandler(req);
    }),
  );
}

Future<void> _montarInicio(WidgetTester tester,
    {Size size = const Size(360, 800)}) async {
  applyViewConfig(tester, size, 1.0);
  addTearDown(() => resetViewConfig(tester));
  await tester.pumpWidget(harnessApp(
      const TutorShell(userId: kTutorId, nombre: 'Roberto Sánchez')));
  await pumpFrames(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadRobotoFromSdk);
  setUp(() {
    setUpHarnessServices();
    _mocks();
  });
  tearDown(() {
    tearDownHarnessServices();
    SessionService().dispose();
  });

  test('AlumnoEnRiesgo.fromJson respeta el contrato del endpoint', () {
    final a = AlumnoEnRiesgo.fromJson(
        Map<String, dynamic>.from(kAlertasFaltasEjemplo.first));
    expect(a.nombre, startsWith('Juan'));
    expect(a.grupo, 'TI-401');
    expect(a.porcentajeGlobal, 52.5);
    expect(a.totalSesiones, 40);
    expect(a.claseIdPrincipal, kClaseId);
    expect(a.materiasEnRiesgo.single.faltas, 5);
  });

  testWidgets('Inicio: KPI con el conteo y máximo 5 alumnos', (tester) async {
    await _montarInicio(tester);
    expect(find.text('Alumnos en riesgo'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Ver todos'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
        find.byType(AlumnoRiesgoTile, skipOffstage: false), findsNWidgets(5));
    expect(find.text('Ver todos'), findsOneWidget);
    // Nivel con ícono + etiqueta (nunca solo color).
    expect(find.text('En riesgo', skipOffstage: false), findsWidgets);
    expect(_urls.any((u) => u.contains('alertas-faltas?umbral=80')), isTrue);
    await unmountTree(tester);
  });

  testWidgets('Ver todos: lista completa, filtro por grupo y ficha de lectura',
      (tester) async {
    await _montarInicio(tester);
    await tester.scrollUntilVisible(find.text('Ver todos'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Ver todos'));
    await pumpFrames(tester);

    expect(find.byType(AlumnosRiesgoScreen), findsOneWidget);
    expect(find.text('7 alumnos'), findsOneWidget);
    expect(find.byType(AlumnoRiesgoTile), findsNWidgets(7));

    await tester.tap(find.widgetWithText(ChoiceChip, 'TI-402'));
    await pumpFrames(tester);
    expect(find.text('3 alumnos'), findsOneWidget);
    expect(find.byType(AlumnoRiesgoTile), findsNWidgets(3));
    expect(find.textContaining('Juan Sebastián'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Todos'));
    await pumpFrames(tester);
    expect(find.byType(AlumnoRiesgoTile), findsNWidgets(7));

    await tester.tap(find.byType(AlumnoRiesgoTile).first);
    await pumpFrames(tester);
    expect(find.byType(FichaAlumnoLecturaScreen), findsOneWidget);
    expect(find.text('Solo consulta'), findsOneWidget);
    expect(_urls.any((u) => u.contains('/alumnos/riesgo-0/clases/$kClaseId/')),
        isTrue);
    // Solo lectura: sin controles de edición.
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('Guardar'), findsNothing);
    await unmountTree(tester);
  });

  testWidgets('Lista vacía: mensaje y sin "Ver todos"', (tester) async {
    _mocks(
        alertas: (_) => http.Response('[]', 200,
            headers: {'content-type': 'application/json; charset=utf-8'}));
    await _montarInicio(tester);
    expect(find.text('Sin alumnos en riesgo'), findsOneWidget);
    expect(find.text('Ver todos'), findsNothing);
    await unmountTree(tester);
  });

  testWidgets('Error del servidor: mensaje y Reintentar recarga',
      (tester) async {
    var fallar = true;
    _mocks(
        alertas: (_) => fallar
            ? http.Response(jsonEncode({'message': 'Error interno'}), 500,
                headers: {'content-type': 'application/json; charset=utf-8'})
            : http.Response(jsonEncode(kAlertasFaltasEjemplo), 200,
                headers: {'content-type': 'application/json; charset=utf-8'}));
    await _montarInicio(tester);
    expect(find.text('No se pudo cargar'), findsWidgets);
    await tester.scrollUntilVisible(find.text('Reintentar'), 200,
        scrollable: find.byType(Scrollable).first);
    fallar = false;
    await tester.tap(find.text('Reintentar'));
    await pumpFrames(tester);
    expect(find.text('7', skipOffstage: false), findsOneWidget);
    await unmountTree(tester);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('Inicio con error y vacío a escala x$scale: sin overflow',
        (tester) async {
      for (final r in [
        http.Response('{"message":"Error interno"}', 500,
            headers: {'content-type': 'application/json; charset=utf-8'}),
        http.Response('[]', 200,
            headers: {'content-type': 'application/json; charset=utf-8'}),
      ]) {
        _mocks(alertas: (_) => r);
        applyViewConfig(tester, const Size(320, 568), scale);
        addTearDown(() => resetViewConfig(tester));
        await tester.pumpWidget(harnessApp(
            const TutorShell(userId: kTutorId, nombre: 'Roberto Sánchez')));
        await pumpFrames(tester);
        await tester.scrollUntilVisible(
          find.textContaining(
              r.statusCode == 500 ? 'Reintentar' : 'Sin alumnos'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await unmountTree(tester);
      }
    });
  }

  testWidgets('Pantalla completa en tableta: sin overflow y filtro visible',
      (tester) async {
    applyViewConfig(tester, const Size(1024, 768), 1.0);
    addTearDown(() => resetViewConfig(tester));
    await tester
        .pumpWidget(harnessApp(const AlumnosRiesgoScreen(tutorId: kTutorId)));
    await pumpFrames(tester);
    expect(find.byType(AlumnoRiesgoTile), findsNWidgets(7));
    expect(find.widgetWithText(ChoiceChip, 'TI-401'), findsOneWidget);
    await unmountTree(tester);
  });
}
