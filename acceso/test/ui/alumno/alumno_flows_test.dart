// Fase 4: flujos del Alumno con mocks (justificante, citas, avisos, detalle).
import 'dart:convert';

import 'package:acceso/navigation/shells/alumno_shell.dart';
import 'package:acceso/screens/justificantes_alumno_screen.dart';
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

/// Cliente simulado: datos del harness + rutas específicas de los flujos.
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
      if (path.endsWith('/faltas-agrupadas')) {
        return http.Response(
          jsonEncode([
            {
              'fecha': '2026-11-20',
              'materias': ['Bases de Datos'],
              'claseIds': ['clase-2'],
            },
            {
              'fecha': '2026-11-21',
              'materias': [kMateriaLarga],
              'claseIds': [kClaseId],
            },
          ]),
          200,
        );
      }
      return harnessHandler(req);
    }),
  );
}

Iterable<_Req> _con(String method, Pattern path) =>
    _reqs.where((r) => r.method == method && r.path.contains(path));

Widget _launcher(Widget Function() destino) => Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => Navigator.push<bool>(
              context,
              MaterialPageRoute(builder: (_) => destino()),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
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

  testWidgets('crear justificante: faltas -> motivo -> evidencia -> enviar',
      (tester) async {
    _instalarMocks(extra: {
      'POST /justificantes/general': (r) =>
          http.Response(jsonEncode({'id': 'j-nuevo'}), 201),
    });
    applyViewConfig(tester, const Size(360, 800), 1.0);
    addTearDown(() => resetViewConfig(tester));
    await tester.pumpWidget(harnessApp(
      _launcher(() => const CrearJustificanteScreen(userId: kAlumnoId)),
    ));
    await tester.tap(find.text('abrir'));
    await pumpFrames(tester);

    // Paso 1: sin selección no avanza.
    expect(find.text('Paso 1 de 4 · Faltas'), findsOneWidget);
    await tester.tap(find.text('Siguiente'));
    await pumpFrames(tester);
    expect(
        find.textContaining('Selecciona al menos una fecha'), findsOneWidget);
    await tester.tap(find.text('2026-11-20'));
    await pumpFrames(tester);
    await tester.tap(find.text('Siguiente'));
    await pumpFrames(tester);

    // Paso 2: validación de campos.
    expect(find.text('Paso 2 de 4 · Motivo'), findsOneWidget);
    await tester.tap(find.text('Siguiente'));
    await pumpFrames(tester);
    expect(find.text('Ingresa un título válido'), findsOneWidget);
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Título / motivo breve'),
        'Consulta médica');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Descripción detallada'),
        'Cita con el especialista del hospital');
    await tester.tap(find.text('Siguiente'));
    await pumpFrames(tester);

    // Paso 3 (evidencia opcional) y 4 (confirmar).
    expect(find.text('Paso 3 de 4 · Evidencia'), findsOneWidget);
    await tester.tap(find.text('Siguiente'));
    await pumpFrames(tester);
    expect(find.text('Paso 4 de 4 · Confirmar'), findsOneWidget);
    expect(find.text('Consulta médica'), findsOneWidget);

    await tester.tap(find.text('Enviar justificante'));
    await pumpFrames(tester);

    final post = _con('POST', '/justificantes/general');
    expect(post, hasLength(1));
    final body = jsonDecode(post.first.body) as Map<String, dynamic>;
    expect(body['titulo'], 'Consulta médica');
    expect(body['fechasFaltas'] ?? body['fechas_faltas'], ['2026-11-20']);
    expect(find.text('Paso 4 de 4 · Confirmar'), findsNothing,
        reason: 'al enviar se cierra el formulario');
    await unmountTree(tester);
  });

  testWidgets('el botón de envío sigue visible con el teclado abierto',
      (tester) async {
    applyViewConfig(tester, const Size(360, 640), 1.0);
    addTearDown(() => resetViewConfig(tester));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpWidget(harnessApp(
      const CrearJustificanteScreen(
          userId: kAlumnoId, initialFecha: '2026-11-20'),
    ));
    await pumpFrames(tester);
    await tester.tap(find.text('Siguiente'));
    await pumpFrames(tester);
    final alto = tester.view.physicalSize.height;
    final rect = tester.getRect(find.text('Siguiente'));
    expect(rect.bottom, lessThanOrEqualTo(alto - 300 + 0.5));
    await unmountTree(tester);
  });

  testWidgets(
      'detalle de materia: KPIs, regla y Justificar preselecciona la falta',
      (tester) async {
    applyViewConfig(tester, const Size(360, 800), 1.0);
    addTearDown(() => resetViewConfig(tester));
    await tester.pumpWidget(harnessApp(const AlumnoShell(
        userId: kAlumnoId, nombre: 'María López', initialIndex: 1)));
    await pumpFrames(tester);
    // Lista con barra de porcentaje y nivel.
    expect(find.text('Registro de asistencias'), findsOneWidget);
    expect(find.text('Excelente'), findsWidgets);

    await tester.tap(find.text(kMateriaLarga).first);
    await pumpFrames(tester);
    expect(find.text('Detalle de asistencia'), findsOneWidget);
    for (final k in ['Presentes', 'Retardos', 'Faltas', 'Justificados']) {
      expect(find.text(k), findsOneWidget, reason: k);
    }
    expect(
        find.textContaining('Retardo: a partir del minuto 6'), findsOneWidget);
    expect(find.textContaining('Sin salida registrada'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Justificar').first, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Justificar').first);
    await pumpFrames(tester);
    expect(find.text('Paso 1 de 4 · Faltas'), findsOneWidget);
    await unmountTree(tester);
  });

  testWidgets('pantalla ancha: lista y detalle lado a lado', (tester) async {
    applyViewConfig(tester, const Size(1280, 800), 1.0);
    addTearDown(() => resetViewConfig(tester));
    await tester.pumpWidget(harnessApp(const AlumnoShell(
        userId: kAlumnoId, nombre: 'María López', initialIndex: 1)));
    await pumpFrames(tester);
    expect(find.text('Registro de asistencias'), findsOneWidget);
    expect(find.text('Presentes'), findsOneWidget,
        reason: 'el detalle se muestra junto a la lista');
    await unmountTree(tester);
  });

  testWidgets('avisos: abrir un aviso lo marca como leído', (tester) async {
    applyViewConfig(tester, const Size(360, 800), 1.0);
    addTearDown(() => resetViewConfig(tester));
    await tester.pumpWidget(harnessApp(const AlumnoShell(
        userId: kAlumnoId, nombre: 'María López', initialIndex: 3)));
    await pumpFrames(tester);
    await tester.tap(find.textContaining('Examen parcial unidad 1').first);
    await pumpFrames(tester);
    expect(_con('POST', '/anuncios/an-1/leido'), isNotEmpty);
    await unmountTree(tester);
  });

  group('Psicología: citas del alumno', () {
    const ana = 'Dra. Ana Patricia Ruiz Domínguez';
    final reloj = DateTime(2026, 12, 10, 8); // jueves

    Future<void> abrirCitas(WidgetTester tester,
        {DateTime Function()? clock}) async {
      applyViewConfig(tester, const Size(360, 800), 1.0);
      addTearDown(() => resetViewConfig(tester));
      await tester.pumpWidget(harnessApp(CitasAlumnoScreen(
          alumnoId: kAlumnoId, nombreAlumno: 'María López', reloj: clock)));
      await pumpFrames(tester);
    }

    Future<void> elegirAna(WidgetTester tester) async {
      await tester.tap(find.text('Agendar cita'));
      await pumpFrames(tester);
      final tarjetaAna = find.ancestor(
          of: find.text(ana), matching: find.byType(Card));
      await tester.tap(find.descendant(
          of: tarjetaAna, matching: find.text('Elegir día y hora')));
      await pumpFrames(tester);
    }

    testWidgets(
        'próxima cita destacada: psicólogo, fecha legible, hora y duración',
        (tester) async {
      await abrirCitas(tester);
      expect(find.text('Tu próxima cita'), findsOneWidget);
      expect(find.text(ana), findsWidgets);
      expect(find.textContaining('50 min'), findsWidgets);
      expect(find.text('Ansiedad por exámenes'), findsOneWidget);
      expect(find.text('Agendada'), findsOneWidget);
      expect(find.text('Cancelar cita'), findsOneWidget);
      // Historial: completada y cancelada con su motivo, cada una con su psicólogo.
      await tester.scrollUntilVisible(find.text('Historial'), 200,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('Con Dr. Beto Salinas'), findsOneWidget);
      await tester.scrollUntilVisible(
          find.textContaining('Motivo de cancelación'), 200,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('Completada'), findsOneWidget);
      expect(find.text('Cancelada'), findsOneWidget);
      await unmountTree(tester);
    });

    testWidgets('cancelar pide confirmación y luego envía PATCH cancelada',
        (tester) async {
      _instalarMocks(extra: {
        'PATCH /psicologia/citas/[^/]+/estado': (r) => http.Response('{}', 200),
      });
      await abrirCitas(tester);
      await tester.tap(find.text('Cancelar cita'));
      await pumpFrames(tester);
      expect(find.text('¿Cancelar esta cita?'), findsOneWidget);
      expect(_con('PATCH', '/estado'), isEmpty, reason: 'aún sin confirmar');
      await tester.tap(find.text('Conservar cita'));
      await pumpFrames(tester);
      expect(_con('PATCH', '/estado'), isEmpty);

      await tester.tap(find.text('Cancelar cita'));
      await pumpFrames(tester);
      await tester.tap(find.text('Sí, cancelar'));
      await pumpFrames(tester);
      final patch = _con('PATCH', '/psicologia/citas/cita-1/estado');
      expect(patch, hasLength(1));
      expect(jsonDecode(patch.first.body)['estado'], 'cancelada');
      await unmountTree(tester);
    });

    testWidgets('tocar una cita abre el detalle con el correo del psicólogo',
        (tester) async {
      await abrirCitas(tester);
      await tester.tap(find.text('Tu próxima cita'));
      await pumpFrames(tester);
      expect(find.text('Detalle de la cita'), findsOneWidget);
      expect(find.text('ana.ruiz@uteq.edu.mx'), findsOneWidget);
      expect(find.text('Duración'), findsOneWidget);
      await unmountTree(tester);
    });

    testWidgets('paso 1: una tarjeta por psicólogo con sus días y horarios',
        (tester) async {
      await abrirCitas(tester);
      await tester.tap(find.text('Agendar cita'));
      await pumpFrames(tester);
      expect(find.text('Elige a tu psicólogo'), findsOneWidget);
      expect(find.text(ana), findsOneWidget, reason: 'una sola tarjeta');
      expect(find.text('Dr. Beto Salinas'), findsOneWidget);
      expect(find.text('Lunes 09:00–13:00'), findsOneWidget);
      expect(find.text('Miércoles 15:00–18:00'), findsOneWidget);
      expect(find.text('Viernes 09:00–12:00'), findsOneWidget);
      expect(find.text('Martes 10:00–14:00'), findsOneWidget);
      await unmountTree(tester);
    });

    testWidgets('flujo completo: psicólogo, día, hora, confirmar y POST',
        (tester) async {
      _instalarMocks(extra: {
        'POST /psicologia/citas': (r) =>
            http.Response(jsonEncode({'id': 'cita-nueva'}), 201),
      });
      await abrirCitas(tester, clock: () => reloj);
      await elegirAna(tester);
      expect(find.text('Paso 2 de 4 · Elige el día'), findsOneWidget);
      expect(find.text('Cita con'), findsOneWidget);
      expect(find.text(ana), findsOneWidget);

      await tester.tap(find.text('Mañana')); // viernes 11
      await pumpFrames(tester);
      expect(find.text('Paso 3 de 4 · Elige la hora'), findsOneWidget);
      expect(find.textContaining('Viernes 11 de diciembre'), findsOneWidget);
      await tester.tap(find.text('09:50 – 10:40'));
      await pumpFrames(tester);
      await tester.tap(find.text('Continuar'));
      await pumpFrames(tester);

      expect(find.text('Paso 4 de 4 · Confirma'), findsOneWidget);
      expect(find.text('Viernes 11 de diciembre'), findsOneWidget);
      expect(find.text('09:50 – 10:40'), findsOneWidget);
      expect(find.text('50 minutos'), findsOneWidget);
      expect(find.textContaining('confidencial'), findsOneWidget);
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Motivo de consulta (opcional)'),
          'Estrés');
      await tester.tap(find.text('Confirmar cita'));
      await pumpFrames(tester);

      final post = _con('POST', '/psicologia/citas');
      expect(post, hasLength(1));
      final body = jsonDecode(post.first.body) as Map<String, dynamic>;
      expect(body['psicologoId'], 'psi-1');
      expect(body['fecha'], '2026-12-11');
      expect(body['horaInicio'], '09:50');
      expect(body['horaFin'], '10:40');
      expect(body['motivo'], 'Estrés');
      // De vuelta en "Mis citas".
      expect(find.text('Tu próxima cita'), findsOneWidget);
      expect(find.textContaining('Cita agendada con'), findsOneWidget);
      await unmountTree(tester);
    });

    testWidgets('una franja ocupada se muestra deshabilitada y no se elige',
        (tester) async {
      _instalarMocks(extra: {
        'GET /psicologia/psicologos/psi-1/ocupados': (r) => http.Response(
            jsonEncode([
              {
                'fecha': '2026-12-11',
                'hora_inicio': '09:00:00',
                'hora_fin': '09:50:00'
              },
            ]),
            200),
      });
      await abrirCitas(tester, clock: () => reloj);
      await elegirAna(tester);
      expect(find.text('2 libres'), findsOneWidget);
      await tester.tap(find.text('Mañana'));
      await pumpFrames(tester);

      final ocupada = find.widgetWithText(ChoiceChip, '09:00 – 09:50 · Ocupado');
      expect(ocupada, findsOneWidget);
      expect(tester.widget<ChoiceChip>(ocupada).onSelected, isNull);
      await tester.tap(ocupada, warnIfMissed: false);
      await pumpFrames(tester);
      final continuar = find.widgetWithText(FilledButton, 'Continuar');
      expect(tester.widget<FilledButton>(continuar).onPressed, isNull,
          reason: 'sin hora elegida no se puede continuar');
      expect(find.widgetWithText(ChoiceChip, '09:50 – 10:40'), findsOneWidget);
      await unmountTree(tester);
    });

    testWidgets('409 al confirmar: avisa, marca la hora ocupada y vuelve',
        (tester) async {
      _instalarMocks(extra: {
        'POST /psicologia/citas': (r) =>
            http.Response(jsonEncode({'message': 'Traslape'}), 409),
      });
      await abrirCitas(tester, clock: () => reloj);
      await elegirAna(tester);
      await tester.tap(find.text('Mañana'));
      await pumpFrames(tester);
      await tester.tap(find.text('09:00 – 09:50'));
      await pumpFrames(tester);
      await tester.tap(find.text('Continuar'));
      await pumpFrames(tester);
      await tester.tap(find.text('Confirmar cita'));
      await pumpFrames(tester);

      expect(find.text('Paso 3 de 4 · Elige la hora'), findsOneWidget);
      expect(find.text('Ese horario acaba de ocuparse. Elige otra hora.'),
          findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, '09:00 – 09:50 · Ocupado'),
          findsOneWidget);
      // Recargó los ocupados del servidor.
      expect(_con('GET', '/ocupados').length, greaterThanOrEqualTo(2));
      await unmountTree(tester);
    });

    testWidgets('si el endpoint de ocupados falla, degrada con aviso',
        (tester) async {
      _instalarMocks(extra: {
        'GET /psicologia/psicologos/psi-1/ocupados': (r) =>
            http.Response('{"message":"no existe"}', 404),
      });
      await abrirCitas(tester, clock: () => reloj);
      await elegirAna(tester);
      expect(find.textContaining('No pudimos verificar'), findsOneWidget);
      await tester.tap(find.text('Mañana'));
      await pumpFrames(tester);
      expect(find.widgetWithText(ChoiceChip, '09:00 – 09:50'), findsOneWidget);
      await unmountTree(tester);
    });

    testWidgets('el botón atrás del flujo regresa un paso', (tester) async {
      await abrirCitas(tester, clock: () => reloj);
      await elegirAna(tester);
      await tester.tap(find.text('Mañana'));
      await pumpFrames(tester);
      expect(find.text('Paso 3 de 4 · Elige la hora'), findsOneWidget);
      await tester.tap(find.byTooltip('Atrás'));
      await pumpFrames(tester);
      expect(find.text('Paso 2 de 4 · Elige el día'), findsOneWidget);
      await unmountTree(tester);
    });
  });
}
