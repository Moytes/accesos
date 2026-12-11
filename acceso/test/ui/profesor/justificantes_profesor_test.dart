// Justificantes del profesor: solo sesiones de sus clases, materia correcta,
// fecha legible, historial, "aplicar todas" y detalle.
import 'dart:convert';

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

void _mocks({Map<String, http.Response Function(http.Request)>? extra}) {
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

Widget _pantalla({String claseId = '', bool embedded = false}) =>
    JustificantesProfesorScreen(
      profesorId: kProfesorId,
      materiaNombre: claseId.isEmpty ? 'Todas mis clases' : 'Móviles',
      grupo: claseId.isEmpty ? '' : 'TI-401',
      claseId: claseId,
      embedded: embedded,
    );

Future<void> _montar(WidgetTester tester, Widget w,
    {Size size = const Size(360, 900), double escala = 1.0}) async {
  applyViewConfig(tester, size, escala);
  addTearDown(() => resetViewConfig(tester));
  await tester.pumpWidget(harnessApp(w));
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

  testWidgets('solo ve sesiones de sus clases, con materia y fecha correctas',
      (tester) async {
    await _montar(tester, _pantalla());
    expect(find.text('Luis Ángel Torres Mendoza'), findsOneWidget);
    expect(find.text('Matrícula: 2021000789'), findsOneWidget);
    expect(find.text('Grupo: TI-401'), findsOneWidget);
    expect(find.textContaining('Aval de Roberto Sánchez'), findsOneWidget);
    expect(find.text('Tutoría: Incapacidad verificada.'), findsOneWidget);
    // Materia · grupo · fecha legible, cada una con su materia real.
    expect(find.text('$kMateriaLarga · TI-401 · 23 nov 2026'), findsOneWidget);
    expect(find.text('Bases de Datos · TI-401 · 24 nov 2026'), findsOneWidget);
    // La sesión de otro profesor NO aparece.
    expect(find.textContaining('Química'), findsNothing);
    expect(find.textContaining('25 nov'), findsNothing);
    // Lo ya dictaminado no está en "Por dictaminar".
    expect(find.text('Carlos Alberto Ramírez'), findsNothing);
    expect(find.text('Por dictaminar (1)'), findsOneWidget);
    await unmountTree(tester);
  });

  testWidgets('"Esta clase" filtra por clase y "Todas" muestra las suyas',
      (tester) async {
    await _montar(tester, _pantalla(claseId: kClaseId, embedded: true));
    expect(find.text('$kMateriaLarga · TI-401 · 23 nov 2026'), findsOneWidget);
    expect(find.textContaining('Bases de Datos'), findsNothing);
    await tester.tap(find.text('Todas'));
    await pumpFrames(tester);
    expect(find.textContaining('Bases de Datos'), findsOneWidget);
    expect(find.textContaining('Química'), findsNothing);
    await unmountTree(tester);
  });

  testWidgets(
      'sin clases_del_profesor tampoco muestra sesiones ajenas filtradas'
      ' por el backend', (tester) async {
    _mocks(extra: {
      r'GET /justificantes/profesor/[^/]+/aprobados': (r) => http.Response(
          jsonEncode([
            {
              'id': 'j-x',
              'user_id': 'u',
              'titulo': 'T',
              'estado_tutor': 'aprobado',
              'users': {'nombre': 'Ana Pérez', 'matricula': '1', 'grupo': 'G'},
              'detalles': [
                {
                  'id': 'dx',
                  'clase_id': 'c1',
                  'materia': 'Álgebra',
                  'grupo': 'G',
                  'fecha_falta': '2026-11-02',
                  'estado_profesor': 'pendiente',
                },
              ],
            }
          ]),
          200),
    });
    await _montar(tester, _pantalla());
    expect(find.text('Álgebra · G · 2 nov 2026'), findsOneWidget);
    await unmountTree(tester);
  });

  testWidgets('Historial usa ?historial=true y muestra lo dictaminado',
      (tester) async {
    await _montar(tester, _pantalla());
    expect(_con('GET', 'aprobados').every((r) => !r.path.contains('historial')),
        isTrue);
    await tester.tap(find.text('Historial'));
    await pumpFrames(tester);
    expect(_con('GET', '/aprobados?historial=true'), hasLength(1));
    expect(find.text('Carlos Alberto Ramírez'), findsOneWidget);
    expect(find.text('Aplicada'), findsOneWidget);
    expect(find.text('Profesor: Justificado.'), findsOneWidget);
    // Sin botones de dictamen en lo ya resuelto.
    expect(find.text('Aplicar justificación'), findsNothing);
    await unmountTree(tester);
  });

  testWidgets('dictamen por sesión y "Aplicar todas" usan solo sus sesiones',
      (tester) async {
    _mocks(extra: {
      r'PATCH /justificantes/detalles/[^/]+/dictaminar': (r) =>
          http.Response('{}', 200),
      r'POST /justificantes/[^/]+/aplicar-general': (r) =>
          http.Response('{}', 200),
    });
    await _montar(tester, _pantalla());
    expect(find.text('Aplicar todas (2)'), findsOneWidget);
    await tester.tap(find.text('Aplicar todas (2)'));
    await pumpFrames(tester);
    await tester.tap(find.text('Aplicar').last);
    await pumpFrames(tester);
    final posts = _con('POST', '/justificantes/j-3/aplicar-general').toList();
    expect(posts, isNotEmpty);
    final claseIds = <String>{};
    final fechas = <String>{};
    for (final p in posts) {
      final b = jsonDecode(p.body) as Map<String, dynamic>;
      claseIds.addAll((b['claseIds'] as List).cast<String>());
      fechas.addAll((b['fechas'] as List).cast<String>());
      expect(b['userId'], 'alu-3');
      expect(b['aceptado'], true);
    }
    expect(claseIds, {kClaseId, 'clase-2'});
    expect(fechas, {'2026-11-23', '2026-11-24'});
    await unmountTree(tester);
  });

  testWidgets('rechazar una sesión envía estadoProfesor=rechazado',
      (tester) async {
    _mocks(extra: {
      r'PATCH /justificantes/detalles/[^/]+/dictaminar': (r) =>
          http.Response('{}', 200),
    });
    await _montar(tester, _pantalla());
    await tester.tap(find.text('Rechazar').first);
    await pumpFrames(tester);
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Rechazar')));
    await pumpFrames(tester);
    final l = _con('PATCH', '/dictaminar').toList();
    expect(l, hasLength(1));
    expect(l.first.path, contains('/detalles/d-4/dictaminar'));
    expect(jsonDecode(l.first.body)['estadoProfesor'], 'rechazado');
    await unmountTree(tester);
  });

  testWidgets('al tocar la tarjeta abre el detalle solo con sus sesiones',
      (tester) async {
    await _montar(tester, _pantalla());
    await tester.tap(find.text('Luis Ángel Torres Mendoza'));
    await pumpFrames(tester);
    expect(find.text('Detalle del justificante'), findsOneWidget);
    expect(find.text('luis.torres@uteq.edu.mx'), findsOneWidget);
    expect(find.text('Lunes 23 de noviembre'), findsOneWidget);
    expect(find.text('Martes 24 de noviembre'), findsOneWidget);
    expect(find.textContaining('Química'), findsNothing);
    expect(find.text('Aplicar justificación'), findsNWidgets(2));
    // Sin acciones del tutor.
    expect(find.text('Aprobar'), findsNothing);
    await unmountTree(tester);
  });

  test('contarDetallesPendientes cuenta solo sesiones pendientes propias', () {
    final lista = <Map<String, dynamic>>[
      {
        'id': 'a',
        'clases_del_profesor': [
          {'clase_id': 'c1'}
        ],
        'detalles': [
          {'id': '1', 'clase_id': 'c1', 'estado_profesor': 'pendiente'},
          {'id': '2', 'clase_id': 'c1', 'estado_profesor': 'aplicado'},
          {'id': '3', 'clase_id': 'c9', 'estado_profesor': 'pendiente'},
        ],
      },
    ];
    expect(contarDetallesPendientes(lista), 1);
  });

  for (final (size, escala) in [
    (const Size(320, 640), 1.0),
    (const Size(320, 640), 2.0),
    (const Size(360, 800), 1.3),
    (const Size(900, 1200), 1.0),
  ]) {
    testWidgets('sin desbordes $size x$escala (lista, historial, detalle)',
        (tester) async {
      await _montar(tester, _pantalla(claseId: kClaseId),
          size: size, escala: escala);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Historial'));
      await pumpFrames(tester);
      expect(tester.takeException(), isNull);
      await tester.tap(find.textContaining('Por dictaminar'));
      await pumpFrames(tester);
      await tester.tap(find.text('Luis Ángel Torres Mendoza'));
      await pumpFrames(tester);
      expect(find.text('Detalle del justificante'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
      await pumpFrames(tester);
      expect(tester.takeException(), isNull);
      await unmountTree(tester);
    });
  }
}
