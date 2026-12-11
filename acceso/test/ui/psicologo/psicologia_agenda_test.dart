// Psicología: agenda por días del psicólogo y desbordes de las pantallas nuevas.
import 'dart:convert';

import 'package:acceso/screens/psicologia_agendar_screen.dart';
import 'package:acceso/screens/psicologia_screens.dart';
import 'package:acceso/service/api_client.dart';
import 'package:acceso/service/session_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../responsive_harness.dart';

class _Req {
  _Req(this.method, this.path, this.body);
  final String method;
  final String path;
  final String body;
}

late List<_Req> _reqs;

void _instalarMocks(
    {Map<String, http.Response Function(http.Request)>? extra}) {
  _reqs = [];
  ApiClient().configureForTest(
    token: 't',
    httpClient: MockClient((req) async {
      _reqs.add(_Req(req.method, req.url.path, req.body));
      final path = req.url.path.replaceFirst(RegExp(r'^.*?/api'), '');
      for (final e in (extra ?? const {}).entries) {
        final parts = e.key.split(' ');
        if (req.method == parts[0] && RegExp(parts[1]).hasMatch(path)) {
          return e.value(req);
        }
      }
      return harnessHandler(req);
    }),
  );
}

Iterable<_Req> _con(String method, Pattern path) =>
    _reqs.where((r) => r.method == method && r.path.contains(path));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadRobotoFromSdk);
  setUp(() {
    setUpHarnessServices();
    _instalarMocks();
  });
  tearDown(() {
    tearDownHarnessServices();
    SessionService().dispose();
  });

  Future<void> abrir(WidgetTester tester,
      {Size size = const Size(360, 800), double scale = 1.0}) async {
    applyViewConfig(tester, size, scale);
    addTearDown(() => resetViewConfig(tester));
    await tester.pumpWidget(harnessApp(const PsicologoDashboardScreen(
        userId: 'psi-1', nombre: 'Dra. Ana Patricia Ruiz Domínguez')));
    await pumpFrames(tester);
  }

  group('Psicólogo: agenda por días', () {
    testWidgets('muestra KPIs, día con citas, alumno y matrícula',
        (tester) async {
      await abrir(tester);
      expect(find.text('Citas hoy'), findsOneWidget);
      expect(find.text('Esta semana'), findsOneWidget);
      expect(find.textContaining('Hoy · '), findsOneWidget);
      expect(find.text('2 citas'), findsWidgets);
      expect(find.text('16:00 – 16:50'), findsOneWidget);
      expect(find.text('María Fernanda López Hernández de la Cruz'),
          findsOneWidget);
      expect(find.text('Matrícula: 2021000123'), findsOneWidget);
      expect(find.text('Carlos Pérez'), findsOneWidget);
      expect(find.text('Matrícula: 2021000456'), findsOneWidget);
      expect(find.text('Agendada'), findsWidgets);
      await unmountTree(tester);
    });

    testWidgets('NO muestra grupo ni motivo en la tarjeta', (tester) async {
      await abrir(tester);
      expect(find.textContaining('TI-401'), findsNothing);
      expect(find.textContaining('TI-402'), findsNothing);
      expect(find.textContaining('Motivo-confidencial'), findsNothing);
      expect(find.textContaining('Motivo'), findsNothing);
      await unmountTree(tester);
    });

    testWidgets('elegir otro día muestra solo sus citas', (tester) async {
      await abrir(tester);
      expect(find.text('Lucía Torres'), findsNothing);
      await tester.tap(find.text('Mañana'));
      await pumpFrames(tester);
      expect(find.textContaining('Mañana · '), findsOneWidget);
      expect(find.text('Lucía Torres'), findsOneWidget);
      expect(find.text('Matrícula: 2022000789'), findsOneWidget);
      expect(find.text('Carlos Pérez'), findsNothing);
      await unmountTree(tester);
    });

    testWidgets('filtros: Historial y Todas', (tester) async {
      await abrir(tester);
      expect(find.text('Jorge Ramírez'), findsNothing);
      await tester.tap(find.text('Historial'));
      await pumpFrames(tester);
      expect(find.text('Jorge Ramírez'), findsOneWidget);
      expect(find.text('Completada'), findsOneWidget);
      expect(find.text('Carlos Pérez'), findsNothing);
      await tester.tap(find.text('Todas'));
      await pumpFrames(tester);
      expect(find.text('Carlos Pérez'), findsOneWidget);
      await unmountTree(tester);
    });

    testWidgets('cancelar exige motivo y envía PATCH', (tester) async {
      _instalarMocks(extra: {
        'PATCH /psicologia/citas/[^/]+/estado': (r) => http.Response('{}', 200),
      });
      await abrir(tester);
      await tester.tap(find.text('Cambiar estado').first);
      await pumpFrames(tester);
      await tester.tap(find.text('Cancelar cita'));
      await pumpFrames(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Cancelar cita'));
      await pumpFrames(tester);
      expect(find.text('Escribe el motivo.'), findsOneWidget);
      expect(_con('PATCH', '/estado'), isEmpty);
      await tester.enterText(
          find.widgetWithText(
              TextFormField, 'Motivo de la cancelación (obligatorio)'),
          'Reprogramación');
      await tester.tap(find.widgetWithText(FilledButton, 'Cancelar cita'));
      await pumpFrames(tester);
      final patch = _con('PATCH', '/psicologia/citas/ag-1/estado');
      expect(patch, hasLength(1));
      final body = jsonDecode(patch.first.body) as Map<String, dynamic>;
      expect(body['estado'], 'cancelada');
      expect(body['motivoCancelacion'], 'Reprogramación');
      await unmountTree(tester);
    });

    testWidgets('abre la nota clínica de la cita', (tester) async {
      _instalarMocks(extra: {
        'GET /psicologia/citas/[^/]+/notas': (r) =>
            http.Response('{"message":"sin nota"}', 404),
      });
      await abrir(tester);
      await tester.tap(find.text('Nota clínica').first);
      await pumpFrames(tester);
      expect(find.text('Expediente Confidencial'), findsOneWidget);
      expect(find.textContaining('María Fernanda'), findsOneWidget);
      expect(_con('GET', '/psicologia/citas/ag-1/notas'), hasLength(1));
      await unmountTree(tester);
    });

    testWidgets('error de agenda muestra reintentar', (tester) async {
      _instalarMocks(extra: {
        'GET /psicologia/citas/psicologo/[^/]+': (r) =>
            http.Response('{"message":"falla"}', 500),
      });
      await abrir(tester);
      expect(find.text('Reintentar'), findsWidgets);
      await unmountTree(tester);
    });
  });

  group('Sin desbordes (320x640 x2.0 y tablet)', () {
    const combos = [
      (Size(320, 640), 2.0),
      (Size(320, 640), 1.3),
      (Size(1024, 768), 1.0),
    ];
    for (final (size, scale) in combos) {
      final et = '${size.width.toInt()}x${size.height.toInt()} x$scale';

      testWidgets('psicólogo: agenda y disponibilidad @ $et', (tester) async {
        await abrir(tester, size: size, scale: scale);
        await tester.tap(find.text('Todas'));
        await pumpFrames(tester);
        await tester.tap(find.text('Disponibilidad'));
        await pumpFrames(tester);
        expect(find.text('Tus horarios de atención'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await unmountTree(tester);
      });

      testWidgets('alumno: mis citas, psicólogos y pasos de agendar @ $et',
          (tester) async {
        applyViewConfig(tester, size, scale);
        addTearDown(() => resetViewConfig(tester));
        await tester.pumpWidget(harnessApp(CitasAlumnoScreen(
          alumnoId: kAlumnoId,
          reloj: () => DateTime(2026, 12, 10, 8),
        )));
        await pumpFrames(tester);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Agendar cita'));
        await pumpFrames(tester);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text('Elegir día y hora').first);
        await tester.pump();
        await tester.tap(find.text('Elegir día y hora').first);
        await pumpFrames(tester);
        expect(find.textContaining('Paso 2 de 4'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.textContaining('libre').first);
        await pumpFrames(tester);
        expect(find.textContaining('Paso 3 de 4'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byType(ChoiceChip).first);
        await pumpFrames(tester);
        await tester.ensureVisible(find.text('Continuar'));
        await tester.pump();
        await tester.tap(find.text('Continuar'));
        await pumpFrames(tester);
        expect(find.textContaining('Paso 4 de 4'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await unmountTree(tester);
      });
    }

    testWidgets('AgendarCitaScreen directa monta sin errores', (tester) async {
      applyViewConfig(tester, const Size(320, 640), 2.0);
      addTearDown(() => resetViewConfig(tester));
      await tester.pumpWidget(harnessApp(AgendarCitaScreen(
          alumnoId: kAlumnoId, psicologo: kPsicologoEjemplo)));
      await pumpFrames(tester);
      expect(find.textContaining('Paso 2 de 4'), findsOneWidget);
      await unmountTree(tester);
    });
  });
}
