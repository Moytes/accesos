// Fase 5: flujos del Profesor con mocks.
import 'dart:convert';

import 'package:acceso/navigation/shells/profesor_shell.dart';
import 'package:acceso/screens/asistencias_materias_screen.dart';
import 'package:acceso/screens/avisos_profesor_screen.dart';
import 'package:acceso/screens/clase_panel_screen.dart';
import 'package:acceso/screens/crear_anuncio_screen.dart';
import 'package:acceso/screens/justificantes_profesor_screen.dart';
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
      _reqs.add(_Req(
          req.method,
          req.url.query.isEmpty
              ? req.url.path
              : '${req.url.path}?${req.url.query}',
          req.body));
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

Widget _tabla({
  bool soloLectura = false,
  String? reservacionId,
  bool embedded = false,
}) =>
    AsistenciasMateriasScreen(
      claseId: kClaseId,
      nombreMateria: 'Móviles',
      grupo: 'TI-401',
      soloLectura: soloLectura,
      reservacionId: reservacionId,
      embedded: embedded,
    );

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

  group('Tabla de asistencia: edición', () {
    testWidgets(
        'compact: P/R/F por fecha, sin opción justificado y con reservacionId',
        (tester) async {
      _instalarMocks(extra: {
        'PATCH /academico/asistencias': (r) => http.Response('{}', 200),
        'PUT /academico/asistencias': (r) => http.Response('{}', 200),
        'POST /academico/asistencias': (r) => http.Response('{}', 200),
      });
      applyViewConfig(tester, const Size(360, 800), 1.0);
      addTearDown(() => resetViewConfig(tester));
      await tester.pumpWidget(harnessApp(_tabla(reservacionId: 'res-9')));
      await pumpFrames(tester);

      expect(find.byType(SegmentedButton<String>), findsWidgets);
      // Solo P/R/F: no hay segmento ni opción "Justificado" editable.
      expect(find.byTooltip('Justificado'), findsNothing);
      expect(find.text('Justificado (J)'), findsNothing);
      expect(find.byTooltip('Presente'), findsWidgets);
      expect(find.byTooltip('Retardo'), findsWidgets);
      expect(find.byTooltip('Falta'), findsWidgets);

      // Cambia al primer alumno a Retardo (R).
      await tester.tap(find.byTooltip('Retardo').first);
      await pumpFrames(tester);
      final llamadas = _reqs.where((r) =>
          r.path.contains('/academico/asistencias') && r.method != 'GET');
      expect(llamadas, isNotEmpty);
      final body = jsonDecode(llamadas.first.body) as Map<String, dynamic>;
      expect(body['estado'] ?? body['nuevoEstado'], 'retardo');
      expect(body['reservacionId'], 'res-9');
      await unmountTree(tester);
    });

    testWidgets('expanded: tabla con diálogo P/R/F (sin Justificado)',
        (tester) async {
      applyViewConfig(tester, const Size(1280, 800), 1.0);
      addTearDown(() => resetViewConfig(tester));
      await tester.pumpWidget(harnessApp(_tabla()));
      await pumpFrames(tester);
      expect(
          find.byKey(const ValueKey('responsive-table-grid')), findsOneWidget);
      expect(find.byType(SegmentedButton<String>), findsNothing);

      await tester.tap(find.text('P').last);
      await pumpFrames(tester);
      expect(find.text('Guardar'), findsOneWidget);
      expect(find.text('Presente (P)'), findsOneWidget);
      expect(find.text('Retardo (R)'), findsOneWidget);
      expect(find.text('Falta (F)'), findsOneWidget);
      expect(find.text('Justificado (J)'), findsNothing);
      await unmountTree(tester);
    });

    for (final (codigo, texto) in [
      (403, 'No tienes permiso'),
      (409, 'cambió en el servidor'),
      (422, 'Estado no permitido'),
    ]) {
      testWidgets('error $codigo muestra un mensaje claro', (tester) async {
        _instalarMocks(extra: {
          'PATCH /academico/asistencias': (r) =>
              http.Response(jsonEncode({'message': 'Detalle'}), codigo),
          'PUT /academico/asistencias': (r) =>
              http.Response(jsonEncode({'message': 'Detalle'}), codigo),
          'POST /academico/asistencias': (r) =>
              http.Response(jsonEncode({'message': 'Detalle'}), codigo),
        });
        applyViewConfig(tester, const Size(360, 800), 1.0);
        addTearDown(() => resetViewConfig(tester));
        await tester.pumpWidget(harnessApp(_tabla()));
        await pumpFrames(tester);
        await tester.tap(find.byTooltip('Presente').first);
        await pumpFrames(tester);
        expect(find.textContaining(texto), findsOneWidget);
        await unmountTree(tester);
      });
    }

    testWidgets(
        'capturar tema: tocar la fecha seleccionada abre el diálogo y guarda',
        (tester) async {
      _instalarMocks(extra: {
        'POST /academico/clases/[^/]+/temas': (r) => http.Response('{}', 200),
        'PUT /academico/clases/[^/]+/temas': (r) => http.Response('{}', 200),
      });
      applyViewConfig(tester, const Size(360, 800), 1.0);
      addTearDown(() => resetViewConfig(tester));
      await tester.pumpWidget(harnessApp(_tabla()));
      await pumpFrames(tester);
      await tester.tap(find.text('Capturar tema').evaluate().isNotEmpty
          ? find.text('Capturar tema')
          : find.text('Editar tema'));
      await pumpFrames(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'Widgets avanzados');
      await tester.tap(find.text('Guardar'));
      await pumpFrames(tester);
      expect(_reqs.where((r) => r.path.contains('/temas') && r.method != 'GET'),
          isNotEmpty);
      await unmountTree(tester);
    });
  });

  group('readOnly (Tutor)', () {
    for (final size in const [
      Size(360, 800),
      Size(700, 900),
      Size(1280, 800)
    ]) {
      testWidgets('sin controles de edición, QR ni temas (${sizeLabel(size)})',
          (tester) async {
        applyViewConfig(tester, size, 1.0);
        addTearDown(() => resetViewConfig(tester));
        await tester.pumpWidget(harnessApp(_tabla(soloLectura: true)));
        await pumpFrames(tester);
        expect(find.textContaining('Solo consulta'), findsOneWidget);
        expect(find.byType(SegmentedButton<String>), findsNothing);
        expect(find.byTooltip('Pase QR'), findsNothing);
        expect(find.text('Capturar tema'), findsNothing);
        expect(find.text('Editar tema'), findsNothing);
        expect(find.text('+ tema'), findsNothing);
        expect(find.byType(Switch), findsNothing);
        // Tocar celdas no abre ningún diálogo de edición.
        await tester.tap(find.text('P').last, warnIfMissed: false);
        await pumpFrames(tester);
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.text('Guardar'), findsNothing);
        await unmountTree(tester);
      });
    }
  });

  testWidgets('panel de clase: recorre las 5 pestañas', (tester) async {
    applyViewConfig(tester, const Size(360, 800), 1.0);
    addTearDown(() => resetViewConfig(tester));
    await tester.pumpWidget(harnessApp(const ClasePanelScreen(
      claseId: kClaseId,
      materiaNombre: 'Móviles',
      grupo: 'TI-401',
      materiaId: 'mat-1',
    )));
    await pumpFrames(tester);
    for (final t in [
      'Asistencia',
      'Temas',
      'Calificaciones',
      'Alumnos',
      'Justificantes',
    ]) {
      expect(find.widgetWithText(Tab, t), findsOneWidget, reason: t);
    }
    expect(find.byTooltip('Lista oficial'), findsOneWidget);
    for (final t in [
      'Temas',
      'Calificaciones',
      'Alumnos',
      'Justificantes',
      'Asistencia'
    ]) {
      final tab = find.widgetWithText(Tab, t);
      await tester.ensureVisible(tab);
      await tester.pump();
      await tester.tap(tab);
      await pumpFrames(tester);
    }
    expect(find.byType(SegmentedButton<String>), findsWidgets);
    await unmountTree(tester);
  });

  testWidgets('lista oficial: llama al endpoint de reportes', (tester) async {
    _instalarMocks(extra: {
      'GET /reportes/lista-asistencia': (r) => http.Response('xlsx-bytes', 200,
          headers: {'content-type': 'application/octet-stream'}),
    });
    applyViewConfig(tester, const Size(360, 800), 1.0);
    addTearDown(() => resetViewConfig(tester));
    await tester.pumpWidget(harnessApp(const ClasePanelScreen(
      claseId: kClaseId,
      materiaNombre: 'Móviles',
      grupo: 'TI-401',
    )));
    await pumpFrames(tester);
    await tester.tap(find.byTooltip('Lista oficial'));
    await pumpFrames(tester);
    expect(find.text('Lista oficial de asistencia'), findsOneWidget);
    await tester.tap(find.textContaining('Descargar'));
    await pumpFrames(tester);
    expect(_con('GET', '/reportes/lista-asistencia'), isNotEmpty);
    await unmountTree(tester);
  });

  testWidgets('dictaminar justificante: aplicar envía el dictamen',
      (tester) async {
    _instalarMocks(extra: {
      'PATCH /justificantes/detalles/[^/]+/dictaminar': (r) =>
          http.Response('{}', 200),
      'POST /justificantes/detalles/[^/]+/dictaminar': (r) =>
          http.Response('{}', 200),
      'PUT /justificantes/detalles/[^/]+/dictaminar': (r) =>
          http.Response('{}', 200),
    });
    applyViewConfig(tester, const Size(360, 800), 1.0);
    addTearDown(() => resetViewConfig(tester));
    await tester.pumpWidget(harnessApp(const JustificantesProfesorScreen(
      profesorId: kProfesorId,
      materiaNombre: 'Móviles',
      grupo: 'TI-401',
      claseId: kClaseId,
    )));
    await pumpFrames(tester);
    expect(find.text('Esta clase'), findsOneWidget);
    await tester.tap(find.text('Aplicar justificación').first);
    await pumpFrames(tester);
    expect(find.text('Comentario docente (opcional)'), findsOneWidget);
    await tester.tap(find.text('Aplicar').last);
    await pumpFrames(tester);
    final llamadas =
        _reqs.where((r) => r.path.contains('/dictaminar') && r.method != 'GET');
    expect(llamadas, hasLength(1));
    expect(
        jsonDecode(llamadas.first.body)['estadoProfesor'] ??
            jsonDecode(llamadas.first.body)['estado_profesor'] ??
            llamadas.first.body,
        contains('aplicado'));
    await unmountTree(tester);
  });

  testWidgets('crear aviso: Mis avisos -> Crear aviso -> publicar',
      (tester) async {
    _instalarMocks(extra: {
      r'POST /anuncios$': (r) =>
          http.Response(jsonEncode({'id': 'an-nuevo'}), 201),
    });
    applyViewConfig(tester, const Size(360, 800), 1.0);
    addTearDown(() => resetViewConfig(tester));
    await tester.pumpWidget(harnessApp(const AvisosProfesorScreen(
      profesorId: kProfesorId,
      nombreProfesor: 'Ana Estrada',
      materias: [
        {'id': 'mat-1', 'nombre': 'Móviles'},
      ],
      materiaId: 'mat-1',
      materiaNombre: 'Móviles',
    )));
    await pumpFrames(tester);
    expect(find.text('Crear aviso'), findsOneWidget);
    await tester.tap(find.text('Crear aviso'));
    await pumpFrames(tester);
    final campos = find.byType(TextField);
    await tester.enterText(campos.at(0), 'Examen el viernes');
    await tester.enterText(campos.at(1), 'Repasen la unidad 2.');
    await tester.ensureVisible(find.text('Publicar aviso'));
    await tester.tap(find.text('Publicar aviso'));
    await pumpFrames(tester);
    expect(_con('POST', '/anuncios'), isNotEmpty);
    await unmountTree(tester);
  });

  test('CrearAnuncioScreen y panel se pueden construir', () {
    expect(const CrearAnuncioScreen(profesorId: 'p'), isA<Widget>());
    expect(const ProfesorShell(userId: 'p', initialIndex: 2), isA<Widget>());
  });
}
