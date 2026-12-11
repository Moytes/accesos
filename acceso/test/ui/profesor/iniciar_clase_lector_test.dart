// Inicio de clase en el lector con código dinámico (6 dígitos + QR).
import 'dart:convert';
import 'dart:io';

import 'package:acceso/screens/clase_panel_screen.dart';
import 'package:acceso/screens/iniciar_clase_lector_screen.dart';
import 'package:acceso/service/api_client.dart';
import 'package:acceso/service/session_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../responsive_harness.dart';

late DateTime _reloj;
late List<http.Request> _posts;
int _llamadas = 0;

/// Instala el mock de `/qr/inicio-clase`. [responder] decide la respuesta; por
/// defecto emite un código nuevo (123456, 123457...) con vigencia de 300 s
/// contados desde el reloj simulado.
void _instalar({
  http.Response Function(http.Request req, int n)? responder,
  bool sinRed = false,
}) {
  _posts = [];
  _llamadas = 0;
  ApiClient().configureForTest(
    token: 't',
    httpClient: MockClient((req) async {
      final path = req.url.path.replaceFirst(RegExp(r'^.*?/api'), '');
      if (req.method == 'POST' && path == '/qr/inicio-clase') {
        _posts.add(req);
        _llamadas++;
        if (sinRed) throw const SocketException('sin red');
        if (responder != null) return responder(req, _llamadas);
        final n = 123455 + _llamadas;
        return http.Response(
          jsonEncode({
            'id': 'ic-$_llamadas',
            'codigo': 'PIN_${n}_a1b2c3d4',
            'codigo_numerico': '$n',
            'expira_at': _reloj
                .add(const Duration(seconds: 300))
                .toUtc()
                .toIso8601String(),
            'segundos_vigencia': 300,
            'clase_id': kClaseId,
            'materia': 'Móviles',
            'grupo': 'TI-401',
          }),
          201,
          headers: {'content-type': 'application/json'},
        );
      }
      return harnessHandler(req);
    }),
  );
}

Widget _pantalla({String? reservacionId}) => IniciarClaseLectorScreen(
      claseId: kClaseId,
      nombreMateria: 'Móviles',
      grupo: 'TI-401',
      reservacionId: reservacionId,
      now: () => _reloj,
    );

/// Avanza el reloj simulado y los timers por [s] segundos (de 1 en 1).
Future<void> _avanzar(WidgetTester tester, int s) async {
  for (var i = 0; i < s; i++) {
    _reloj = _reloj.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadRobotoFromSdk);
  setUp(() {
    setUpHarnessServices();
    _reloj = DateTime(2026, 12, 10, 8, 0, 0);
    _instalar();
  });
  tearDown(() {
    tearDownHarnessServices();
    SessionService().dispose();
  });

  testWidgets('muestra el código agrupado, el QR, la nota y las instrucciones',
      (tester) async {
    applyViewConfig(tester, const Size(360, 800), 1.0);
    addTearDown(() => resetViewConfig(tester));
    await tester.pumpWidget(harnessApp(_pantalla(reservacionId: 'res-9')));
    await pumpFrames(tester);

    expect(find.text('123 456'), findsOneWidget);
    expect(find.byKey(const ValueKey('qr-PIN_123456_a1b2c3d4')), findsOneWidget);
    expect(find.text('Móviles · TI-401'), findsWidgets);
    expect(find.textContaining('pulsa [A]'), findsOneWidget);
    expect(find.textContaining('Escanea este QR'), findsOneWidget);
    expect(find.textContaining('iniciar y cerrar la clase'), findsOneWidget);
    expect(find.textContaining('otra vez para cerrar'), findsWidgets);
    expect(find.textContaining('teclear el código directamente y pulsar [#]'),
        findsOneWidget);
    expect(find.textContaining('caduca en 5 minutos'), findsOneWidget);
    expect(find.text('Vence en 05:00'), findsOneWidget);
    expect(find.text('Generar otro'), findsOneWidget);

    expect(_posts, hasLength(1));
    final body = jsonDecode(_posts.single.body) as Map<String, dynamic>;
    expect(body['claseId'], kClaseId);
    expect(body['reservacionId'], 'res-9');
    await unmountTree(tester);
  });

  testWidgets('cuenta regresiva y renovación automática al expirar',
      (tester) async {
    applyViewConfig(tester, const Size(360, 800), 1.0);
    addTearDown(() => resetViewConfig(tester));
    await tester.pumpWidget(harnessApp(_pantalla()));
    await pumpFrames(tester);
    expect(find.text('123 456'), findsOneWidget);
    expect(_llamadas, 1);

    await _avanzar(tester, 61);
    expect(find.text('Vence en 03:59'), findsOneWidget);
    final barra = tester
        .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator));
    expect(barra.value, closeTo(239 / 300, 0.01));
    expect(_llamadas, 1);

    await _avanzar(tester, 239); // llega a 0: renueva solo
    await pumpFrames(tester);
    expect(_llamadas, 2);
    expect(find.text('123 457'), findsOneWidget);
    expect(find.text('Vence en 05:00'), findsOneWidget);
    await unmountTree(tester);
  });

  testWidgets('"Generar otro" pide un código nuevo', (tester) async {
    applyViewConfig(tester, const Size(360, 800), 1.0);
    addTearDown(() => resetViewConfig(tester));
    await tester.pumpWidget(harnessApp(_pantalla()));
    await pumpFrames(tester);
    final boton = find.text('Generar otro');
    await tester.ensureVisible(boton);
    await tester.tap(boton);
    await pumpFrames(tester);
    expect(_llamadas, 2);
    expect(find.text('123 457'), findsOneWidget);
    await unmountTree(tester);
  });

  testWidgets('403: solo el titular, con Reintentar', (tester) async {
    _instalar(
      responder: (req, n) => http.Response(
        jsonEncode({'message': 'Prohibido'}),
        403,
        headers: {'content-type': 'application/json'},
      ),
    );
    applyViewConfig(tester, const Size(360, 800), 1.0);
    addTearDown(() => resetViewConfig(tester));
    await tester.pumpWidget(harnessApp(_pantalla()));
    await pumpFrames(tester);
    expect(
        find.text('Solo el titular puede iniciar esta clase'), findsOneWidget);
    expect(find.byType(QrImageView), findsNothing);
    expect(find.text('Reintentar'), findsOneWidget);
    await unmountTree(tester);
  });

  testWidgets('sin conexión: aviso y Reintentar recupera el código',
      (tester) async {
    _instalar(sinRed: true);
    applyViewConfig(tester, const Size(360, 800), 1.0);
    addTearDown(() => resetViewConfig(tester));
    await tester.pumpWidget(harnessApp(_pantalla()));
    await pumpFrames(tester);
    expect(find.text('Sin conexión para generar el código'), findsOneWidget);
    expect(find.byType(QrImageView), findsNothing);

    _instalar(); // vuelve la red
    await tester.tap(find.text('Reintentar'));
    await pumpFrames(tester);
    expect(find.text('123 456'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
    await unmountTree(tester);
  });

  testWidgets('el panel de clase abre "Iniciar en el lector"', (tester) async {
    applyViewConfig(tester, const Size(360, 800), 1.0);
    addTearDown(() => resetViewConfig(tester));
    _reloj = DateTime.now();
    await tester.pumpWidget(harnessApp(const ClasePanelScreen(
      claseId: kClaseId,
      materiaNombre: 'Móviles',
      grupo: 'TI-401',
    )));
    await pumpFrames(tester);
    await tester.tap(find.byTooltip('Iniciar en el lector'));
    await pumpFrames(tester);
    expect(find.byType(IniciarClaseLectorScreen), findsOneWidget);
    expect(find.text('123 456'), findsOneWidget);
    expect(_posts, hasLength(1));
    await unmountTree(tester);
  });

  group('sin overflow en 320x640 con escala 2.0', () {
    for (final caso in const ['codigo', '403', 'sin_red']) {
      testWidgets(caso, (tester) async {
        if (caso == '403') {
          _instalar(responder: (r, n) => http.Response('{}', 403));
        } else if (caso == 'sin_red') {
          _instalar(sinRed: true);
        }
        applyViewConfig(tester, const Size(320, 640), 2.0);
        addTearDown(() => resetViewConfig(tester));
        await tester.pumpWidget(harnessApp(_pantalla()));
        await pumpFrames(tester);
        expect(tester.takeException(), isNull);
        await unmountTree(tester);
      });
    }
  });

  test('agruparCodigo agrupa de 3 en 3', () {
    expect(agruparCodigo('123456'), '123 456');
    expect(agruparCodigo('12 34 56'), '123 456');
  });
}
