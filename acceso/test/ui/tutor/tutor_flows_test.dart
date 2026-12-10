// Fase 6: flujos del Tutor (solo lectura + revisión de justificantes) y del
// Profesor (solicitar salón).
import 'dart:convert';

import 'package:acceso/navigation/shells/tutor_shell.dart';
import 'package:acceso/screens/asistencias_materias_screen.dart';
import 'package:acceso/screens/justificantes_tutor_screen.dart';
import 'package:acceso/screens/materias.dart';
import 'package:acceso/screens/pedir_salon_screen.dart';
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

Finder _nav(String t) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(t),
    );

/// Textos y controles que el Tutor NO debe tener en ninguna pantalla.
void _sinControlesProhibidos(WidgetTester tester) {
  for (final t in [
    'Crear aviso',
    'Nuevo aviso',
    'Solicitar salón',
    'Nuevo justificante',
    'Capturar tema',
    'Editar tema',
    '+ tema',
    'Guardar',
  ]) {
    expect(find.text(t), findsNothing, reason: t);
  }
  expect(find.textContaining('Psicolog'), findsNothing);
  expect(find.textContaining('QR'), findsNothing);
  expect(find.byTooltip('Pase QR'), findsNothing);
  expect(find.byTooltip('Pase QR de clase'), findsNothing);
  expect(find.byType(FloatingActionButton), findsNothing);
  expect(find.byType(SegmentedButton<String>), findsNothing);
  expect(find.byType(Switch), findsNothing);
}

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

  group('Tutor: sin controles de edición', () {
    testWidgets('pestañas Inicio, Grupos, Justificantes y Más', (tester) async {
      applyViewConfig(tester, const Size(360, 800), 1.0);
      addTearDown(() => resetViewConfig(tester));
      await tester.pumpWidget(harnessApp(
          const TutorShell(userId: kTutorId, nombre: 'Roberto Sánchez')));
      await pumpFrames(tester);
      for (final t in ['Inicio', 'Grupos', 'Justificantes', 'Más']) {
        expect(_nav(t), findsOneWidget, reason: t);
        await tester.tap(_nav(t));
        await pumpFrames(tester);
        _sinControlesProhibidos(tester);
      }
      // Solo hay 4 destinos: sin Avisos, Clases ni Hoy.
      expect(_nav('Avisos'), findsNothing);
      expect(_nav('Clases'), findsNothing);
      await unmountTree(tester);
    });

    for (final size in const [
      Size(360, 800),
      Size(700, 900),
      Size(1280, 800)
    ]) {
      testWidgets(
          'materias y tabla de asistencia en consulta (${sizeLabel(size)})',
          (tester) async {
        applyViewConfig(tester, size, 1.0);
        addTearDown(() => resetViewConfig(tester));
        await tester.pumpWidget(harnessApp(
            const MateriasScreen(grupo: 'TI-401', soloLectura: true)));
        await pumpFrames(tester);
        expect(find.text('Solo consulta'), findsOneWidget);
        _sinControlesProhibidos(tester);
        await tester.tap(find.text(kMateriaLarga).first);
        await pumpFrames(tester);
        expect(find.textContaining('Solo consulta'), findsOneWidget);
        _sinControlesProhibidos(tester);
        await unmountTree(tester);
      });
    }
  });

  testWidgets('ficha del alumno en solo lectura (estadísticas, faltas, kárdex)',
      (tester) async {
    applyViewConfig(tester, const Size(360, 800), 1.0);
    addTearDown(() => resetViewConfig(tester));
    await tester.pumpWidget(harnessApp(const AsistenciasMateriasScreen(
      claseId: kClaseId,
      nombreMateria: 'Móviles',
      grupo: 'TI-401',
      soloLectura: true,
    )));
    await pumpFrames(tester);
    await tester.tap(find.text('Ver ficha').first);
    await pumpFrames(tester);
    expect(find.text('Ficha del alumno'), findsOneWidget);
    expect(find.text('Solo consulta'), findsOneWidget);
    for (final k in ['Presentes', 'Retardos', 'Faltas', 'Justificados']) {
      expect(find.text(k), findsOneWidget, reason: k);
    }
    expect(find.text('Kárdex'), findsOneWidget);
    expect(find.text('Justificar'), findsNothing);
    _sinControlesProhibidos(tester);
    expect(_con('GET', '/calificaciones/kardex/'), isNotEmpty);
    expect(_con('GET', '/estadisticas'), isNotEmpty);
    // Solo lecturas: ninguna escritura durante la ficha.
    expect(_reqs.where((r) => r.method != 'GET'), isEmpty);
    await unmountTree(tester);
  });

  group('Justificantes del tutor', () {
    testWidgets('filtro por defecto Pendientes; acciones solo en pendientes',
        (tester) async {
      applyViewConfig(tester, const Size(360, 800), 1.0);
      addTearDown(() => resetViewConfig(tester));
      await tester.pumpWidget(
          harnessApp(const JustificantesTutorScreen(tutorId: kTutorId)));
      await pumpFrames(tester);
      expect(find.text('Aprobar'), findsOneWidget);
      expect(find.text('Rechazar'), findsOneWidget);
      expect(find.text('Pendiente'), findsWidgets);
      // El aprobado no aparece en "Pendientes".
      expect(find.text('Carlos Alberto Ramírez'), findsNothing);

      await tester.tap(find.textContaining('Aprobados'));
      await pumpFrames(tester);
      expect(find.text('Carlos Alberto Ramírez'), findsOneWidget);
      expect(find.text('Aprobar'), findsNothing);
      expect(find.text('Rechazar'), findsNothing);
      await unmountTree(tester);
    });

    testWidgets('rechazar exige motivo y envía la revisión', (tester) async {
      _instalarMocks(extra: {
        'PATCH /justificantes/[^/]+/revisar': (r) => http.Response('{}', 200),
      });
      applyViewConfig(tester, const Size(360, 800), 1.0);
      addTearDown(() => resetViewConfig(tester));
      await tester.pumpWidget(
          harnessApp(const JustificantesTutorScreen(tutorId: kTutorId)));
      await pumpFrames(tester);
      await tester.tap(find.text('Rechazar'));
      await pumpFrames(tester);
      // Sin motivo no cierra ni envía.
      await tester.tap(find.widgetWithText(FilledButton, 'Rechazar'));
      await pumpFrames(tester);
      expect(find.text('Indica el motivo del rechazo.'), findsOneWidget);
      expect(_con('PATCH', '/revisar'), isEmpty);
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Motivo de rechazo (obligatorio)'),
          'Evidencia ilegible');
      await tester.tap(find.widgetWithText(FilledButton, 'Rechazar'));
      await pumpFrames(tester);
      final llamadas = _con('PATCH', '/justificantes/j-1/revisar');
      expect(llamadas, hasLength(1));
      final body = jsonDecode(llamadas.first.body) as Map<String, dynamic>;
      expect(body['nuevoEstado'], 'rechazado');
      expect(body['comentario'], 'Evidencia ilegible');
      await unmountTree(tester);
    });

    testWidgets('aprobar (motivo opcional) envía la revisión', (tester) async {
      _instalarMocks(extra: {
        'PATCH /justificantes/[^/]+/revisar': (r) => http.Response('{}', 200),
      });
      applyViewConfig(tester, const Size(360, 800), 1.0);
      addTearDown(() => resetViewConfig(tester));
      await tester.pumpWidget(
          harnessApp(const JustificantesTutorScreen(tutorId: kTutorId)));
      await pumpFrames(tester);
      await tester.tap(find.text('Aprobar'));
      await pumpFrames(tester);
      await tester.tap(find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Aprobar')));
      await pumpFrames(tester);
      final llamadas = _con('PATCH', '/justificantes/j-1/revisar');
      expect(llamadas, hasLength(1));
      expect(jsonDecode(llamadas.first.body)['nuevoEstado'], 'aprobado');
      await unmountTree(tester);
    });
  });

  testWidgets('lista oficial desde el Inicio del tutor llama al endpoint',
      (tester) async {
    _instalarMocks(extra: {
      'GET /reportes/lista-asistencia': (r) => http.Response('xlsx', 200),
    });
    applyViewConfig(tester, const Size(360, 800), 1.0);
    addTearDown(() => resetViewConfig(tester));
    await tester.pumpWidget(harnessApp(
        const TutorShell(userId: kTutorId, nombre: 'Roberto Sánchez')));
    await pumpFrames(tester);
    await tester.scrollUntilVisible(
      find.text('Lista oficial de asistencia'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Lista oficial de asistencia'));
    await pumpFrames(tester);
    // 2 grupos: elige el primero y luego la primera clase.
    await tester.tap(find.text('Grupo TI-401').last);
    await pumpFrames(tester);
    await tester.tap(find.text(kMateriaLarga).last);
    await pumpFrames(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.textContaining('Descargar'));
    await pumpFrames(tester);
    expect(_con('GET', '/reportes/lista-asistencia'), isNotEmpty);
    await unmountTree(tester);
  });

  testWidgets('profesor: solicitar salón reserva con los datos del formulario',
      (tester) async {
    _instalarMocks(extra: {
      'POST /salones/reservar': (r) =>
          http.Response(jsonEncode({'success': true, 'id': 'res-n'}), 200),
    });
    applyViewConfig(tester, const Size(360, 900), 1.0);
    addTearDown(() => resetViewConfig(tester));
    await tester.pumpWidget(harnessApp(const PedirSalonScreen(
      profesorId: kProfesorId,
      nombreProfesor: 'Ana Estrada',
      numeroEmpleado: 'E-123',
    )));
    await pumpFrames(tester);
    expect(find.text('Mis reservaciones activas'), findsOneWidget);
    expect(find.text('Mis clases de hoy (cambio de aula)'), findsOneWidget);
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Materia o actividad'),
        'Asesoría de Flutter');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Motivo de solicitud'),
        'Dudas del proyecto final');
    final boton = find.text('Confirmar reservación');
    await tester.ensureVisible(boton);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(boton);
    await pumpFrames(tester);
    final post = _con('POST', '/salones/reservar');
    expect(post, hasLength(1));
    final body = jsonDecode(post.first.body) as Map<String, dynamic>;
    expect(body['materia'], 'Asesoría de Flutter');
    expect(body['numeroEmpleado'], 'E-123');
    expect(body['profesorId'], kProfesorId);
    await unmountTree(tester);
  });
}
