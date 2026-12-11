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
    Future<void> montar(WidgetTester tester,
        {Size size = const Size(360, 800)}) async {
      applyViewConfig(tester, size, 1.0);
      addTearDown(() => resetViewConfig(tester));
      await tester.pumpWidget(
          harnessApp(const JustificantesTutorScreen(tutorId: kTutorId)));
      await pumpFrames(tester);
    }

    testWidgets(
        'lista Pendientes por estado_tutor: nombre, matrícula, sesiones y fechas',
        (tester) async {
      await montar(tester);
      // Datos del alumno desde users.*; resumen y rango legibles.
      expect(find.text('María Fernanda López Hernández'), findsOneWidget);
      expect(find.text('2021000123 · TI-401'), findsOneWidget);
      expect(find.text('2 sesiones · 2 materias'), findsOneWidget);
      expect(find.text('20–21 nov 2026'), findsOneWidget);
      expect(find.textContaining('Recibido:'), findsOneWidget);
      expect(find.text('MF'), findsOneWidget);
      // Las acciones ya no están en la lista (viven en el detalle).
      expect(find.text('Aprobar'), findsNothing);
      expect(find.text('Rechazar'), findsNothing);
      // Aprobados NO aparecen en Pendientes.
      expect(find.text('Carlos Alberto Ramírez'), findsNothing);
      expect(find.textContaining('Pendientes (1)'), findsOneWidget);

      await tester.tap(find.textContaining('Aprobados'));
      await pumpFrames(tester);
      // Aprobado por el tutor aunque el profesor ya dictaminó (estado sintético
      // 'aplicado'): sigue en Aprobados.
      expect(find.text('Carlos Alberto Ramírez'), findsOneWidget);
      expect(find.text('Luis Ángel Torres Mendoza'), findsOneWidget);
      expect(find.text('23–25 nov 2026'), findsOneWidget);
      expect(find.text('María Fernanda López Hernández'), findsNothing);

      await tester.tap(find.textContaining('Todos'));
      await pumpFrames(tester);
      expect(find.text('María Fernanda López Hernández'), findsOneWidget);
      expect(find.text('Carlos Alberto Ramírez'), findsOneWidget);
      await unmountTree(tester);
    });

    testWidgets(
        'al tocar la tarjeta abre el detalle con materias y seguimiento',
        (tester) async {
      await montar(tester);
      await tester.tap(find.text('María Fernanda López Hernández'));
      await pumpFrames(tester);
      expect(find.text('Detalle del justificante'), findsOneWidget);
      expect(find.text('Matrícula: 2021000123'), findsOneWidget);
      expect(find.text('maria.lopez@uteq.edu.mx'), findsOneWidget);
      expect(find.text('Justificante por cita médica en el hospital general'),
          findsOneWidget);
      expect(
          find.text(
              'Cita médica programada con especialista en traumatología.'),
          findsOneWidget);
      // Tutor pendiente: espera de revisión + materias incluidas, sin estados.
      expect(find.text('Dictamen por materia'), findsOneWidget);
      expect(find.text('En espera de la revisión del tutor'), findsOneWidget);
      expect(
          find.textContaining(
              '$kMateriaLarga · TI-401 · viernes 20 de noviembre'),
          findsOneWidget);
      expect(
          find.textContaining(
              'Bases de Datos · TI-401 · sábado 21 de noviembre'),
          findsOneWidget);
      expect(find.text('Por dictaminar (1)'), findsNothing);
      // Línea de tiempo.
      await tester.scrollUntilVisible(
        find.text('Revisión del tutor pendiente'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Enviado'), findsOneWidget);
      expect(find.text('Revisión del tutor pendiente'), findsOneWidget);
      // Barra inferior fija con las dos acciones.
      expect(find.text('Aprobar'), findsOneWidget);
      expect(find.text('Rechazar'), findsOneWidget);
      await unmountTree(tester);
    });

    testWidgets('el detalle de un aprobado no ofrece acciones y muestra aval',
        (tester) async {
      await montar(tester);
      await tester.tap(find.textContaining('Aprobados'));
      await pumpFrames(tester);
      await tester.tap(find.text('Carlos Alberto Ramírez'));
      await pumpFrames(tester);
      expect(find.text('Detalle del justificante'), findsOneWidget);
      expect(find.text('Aprobar'), findsNothing);
      expect(find.text('Rechazar'), findsNothing);
      expect(
          find.text('Comentario del profesor: Justificado.'), findsOneWidget);
      expect(find.text('Aprobadas por el profesor (1)'), findsOneWidget);
      expect(find.text('1 de 1 materias dictaminadas'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Aprobado por el tutor'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Roberto Sánchez'), findsOneWidget);
      expect(find.textContaining('Aprobado con evidencia.'), findsOneWidget);
      await unmountTree(tester);
    });

    testWidgets('rechazar desde el detalle exige motivo y envía la revisión',
        (tester) async {
      _instalarMocks(extra: {
        'PATCH /justificantes/[^/]+/revisar': (r) => http.Response('{}', 200),
      });
      await montar(tester);
      await tester.tap(find.text('María Fernanda López Hernández'));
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
      // Vuelve a la lista y la recarga.
      expect(find.text('Detalle del justificante'), findsNothing);
      expect(
          _con('GET', '/justificantes/tutor/').length, greaterThanOrEqualTo(2));
      await unmountTree(tester);
    });

    testWidgets(
        'aprobar desde el detalle (observación opcional) envía la revisión',
        (tester) async {
      _instalarMocks(extra: {
        'PATCH /justificantes/[^/]+/revisar': (r) => http.Response('{}', 200),
      });
      await montar(tester);
      await tester.tap(find.text('María Fernanda López Hernández'));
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
      expect(find.text('Detalle del justificante'), findsNothing);
      await unmountTree(tester);
    });

    testWidgets('403 sin permiso muestra el mensaje y no cierra el detalle',
        (tester) async {
      _instalarMocks(extra: {
        'PATCH /justificantes/[^/]+/revisar': (r) =>
            http.Response(jsonEncode({'message': 'Sin permiso'}), 403),
      });
      await montar(tester);
      await tester.tap(find.text('María Fernanda López Hernández'));
      await pumpFrames(tester);
      await tester.tap(find.text('Aprobar'));
      await pumpFrames(tester);
      await tester.tap(find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Aprobar')));
      await pumpFrames(tester);
      expect(find.text('Detalle del justificante'), findsOneWidget);
      await unmountTree(tester);
    });

    for (final (size, escala) in [
      (const Size(320, 640), 2.0),
      (const Size(320, 640), 1.3),
      (const Size(800, 1100), 1.0),
    ]) {
      testWidgets('sin desbordes: lista y detalle $size x$escala',
          (tester) async {
        applyViewConfig(tester, size, escala);
        addTearDown(() => resetViewConfig(tester));
        await tester.pumpWidget(
            harnessApp(const JustificantesTutorScreen(tutorId: kTutorId)));
        await pumpFrames(tester);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('María Fernanda López Hernández'));
        await pumpFrames(tester);
        expect(find.text('Detalle del justificante'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
        await pumpFrames(tester);
        expect(tester.takeException(), isNull);
        await unmountTree(tester);
      });
    }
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
