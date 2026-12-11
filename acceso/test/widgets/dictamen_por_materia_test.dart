// Sección "Dictamen por materia" / "Estado por materia" y chip general del
// alumno: caso real (1 aplicada + 1 pendiente) y overflow a 320x640 x2.0.
import 'dart:convert';

import 'package:acceso/models/justificante.dart';
import 'package:acceso/screens/justificante_detalle_screen.dart';
import 'package:acceso/screens/justificantes_alumno_screen.dart';
import 'package:acceso/service/api_client.dart';
import 'package:acceso/widgets/dictamen_por_materia.dart';
import 'package:acceso/widgets/justificante_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../ui/responsive_harness.dart';

Map<String, dynamic> _ses(
        String id, String clase, String materia, String fecha, String estado,
        {String? comentario, String? revision}) =>
    {
      'id': id,
      'clase_id': clase,
      'materia': materia,
      'grupo': 'ADM-5A',
      'fecha_falta': fecha,
      'estado_profesor': estado,
      'profesor_id': 'p-1',
      'profesor_comentario': comentario,
      'fecha_revision_profesor': revision,
    };

Map<String, dynamic> _just(String tutor, List<Map<String, dynamic>> detalles,
        {String estado = 'aprobado'}) =>
    {
      'id': 'j-9',
      'user_id': 'alu-1',
      'titulo': 'Cita médica',
      'asunto': 'Consulta',
      'estado_tutor': tutor,
      'estado': estado,
      'tutor_nombre': 'Roberto Sánchez',
      'fecha_envio': '2026-12-08T10:00:00Z',
      'fechas_faltas': '2026-12-08',
      'users': {
        'nombre': 'Ana Pérez',
        'matricula': '2021',
        'grupo': 'ADM-5A',
        'correo': 'a@x.mx',
      },
      'detalles': detalles,
    };

final _real = _just('aprobado', [
  _ses('d1', 'c-adm', 'Administración Estratégica', '2026-12-08', 'aplicado',
      comentario: 'Justificado', revision: '2026-12-09T20:30:00Z'),
  _ses('d2', 'c-fin', 'Finanzas Corporativas', '2026-12-08', 'pendiente'),
]);

const _docentes = {
  'c-adm': 'Gustavo Ruiz González',
  'c-fin': 'Daniela Rodríguez López',
};

Future<void> _montar(WidgetTester t, Widget w,
    {Size size = const Size(360, 800), double scale = 1.0}) async {
  applyViewConfig(t, size, scale);
  addTearDown(() => resetViewConfig(t));
  await t
      .pumpWidget(harnessApp(Scaffold(body: SingleChildScrollView(child: w))));
  await t.pump();
}

void _mocks() {
  ApiClient().configureForTest(
    token: 't',
    httpClient: MockClient((req) async {
      final path = req.url.path.replaceFirst(RegExp(r'^.*?/api'), '');
      http.Response j(Object o) => http.Response(jsonEncode(o), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
      if (RegExp(r'^/justificantes/alumno/[^/]+$').hasMatch(path)) {
        return j([_real]);
      }
      if (RegExp(r'^/academico/estudiantes/[^/]+/datos$').hasMatch(path)) {
        return j({
          'materias': [
            {'id': 'c-adm', 'docente': 'Gustavo Ruiz González'},
            {'id': 'c-fin', 'docente': 'Daniela Rodríguez López'},
          ]
        });
      }
      if (RegExp(r'^/academico/grupos/ADM-5A/materias$').hasMatch(path)) {
        return j([
          {'id': 'c-adm', 'profesor_nombre': 'Gustavo Ruiz González'},
          {'clase_id': 'c-fin', 'profesor_nombre': 'Daniela Rodríguez López'},
        ]);
      }
      return harnessHandler(req);
    }),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadRobotoFromSdk);
  setUp(setUpHarnessServices);
  tearDown(tearDownHarnessServices);

  group('DictamenPorMateria (tutor)', () {
    testWidgets('caso real: aplicada + pendiente, 1 de 2 y docentes',
        (t) async {
      await _montar(
          t,
          DictamenPorMateria(
              justificante: Justificante.fromJson(_real),
              docentesPorClase: _docentes));
      expect(find.text('Dictamen por materia'), findsOneWidget);
      expect(find.text('1 de 2 materias dictaminadas'), findsOneWidget);
      expect(find.text('1 aprobada · 1 por dictaminar'), findsOneWidget);
      expect(find.text('Aprobadas por el profesor (1)'), findsOneWidget);
      expect(find.text('Por dictaminar (1)'), findsOneWidget);
      expect(find.text('Rechazadas (0)'), findsNothing);
      expect(find.text('Administración Estratégica · ADM-5A'), findsOneWidget);
      expect(find.text('Finanzas Corporativas · ADM-5A'), findsOneWidget);
      expect(find.text('Docente: Gustavo Ruiz González'), findsOneWidget);
      expect(find.text('Docente: Daniela Rodríguez López'), findsOneWidget);
      expect(find.text('Martes 8 de diciembre'), findsNWidgets(2));
      expect(find.text('Esperando dictamen del docente'), findsOneWidget);
      expect(find.textContaining('Dictaminada el '), findsOneWidget);
      expect(find.text('Comentario del profesor: Justificado'), findsOneWidget);
      // El bloque aprobado va antes que el pendiente.
      expect(t.getTopLeft(find.text('Aprobadas por el profesor (1)')).dy,
          lessThan(t.getTopLeft(find.text('Por dictaminar (1)')).dy));
      expect(
          find.bySemanticsLabel(RegExp(
              r'Finanzas Corporativas, ADM-5A, 8 de diciembre, por dictaminar')),
          findsOneWidget);
    });

    testWidgets('sin mapa de docentes no muestra docente', (t) async {
      await _montar(
          t, DictamenPorMateria(justificante: Justificante.fromJson(_real)));
      expect(find.textContaining('Docente:'), findsNothing);
    });

    testWidgets('tutor pendiente y rechazado', (t) async {
      await _montar(
          t,
          DictamenPorMateria(
              justificante: Justificante.fromJson(_just(
                  'pendiente',
                  [
                    _ses('d1', 'c-fin', 'Finanzas Corporativas', '2026-12-08',
                        'pendiente'),
                  ],
                  estado: 'pendiente'))));
      expect(find.text('En espera de la revisión del tutor'), findsOneWidget);
      expect(find.textContaining('Por dictaminar'), findsNothing);
      expect(find.textContaining('dictaminadas'), findsNothing);

      await _montar(
          t,
          DictamenPorMateria(
              justificante: Justificante.fromJson(_just(
                  'rechazado',
                  [
                    _ses('d1', 'c-fin', 'Finanzas Corporativas', '2026-12-08',
                        'pendiente'),
                  ],
                  estado: 'rechazado'))));
      expect(find.text('Rechazado por Tutoría: no se envió a los profesores'),
          findsOneWidget);
    });

    testWidgets('materia con varias fechas: una fila con sus fechas',
        (t) async {
      await _montar(
          t,
          DictamenPorMateria(
              justificante: Justificante.fromJson(_just('aprobado', [
            _ses('d1', 'c-fin', 'Finanzas Corporativas', '2026-12-08',
                'aplicado'),
            _ses('d2', 'c-fin', 'Finanzas Corporativas', '2026-12-09',
                'aplicado'),
            _ses('d3', 'c-fin', 'Finanzas Corporativas', '2026-12-10',
                'rechazado',
                comentario: 'Sin evidencia'),
          ]))));
      expect(find.text('Finanzas Corporativas · ADM-5A'), findsNWidgets(2));
      expect(find.text('Martes 8 de diciembre'), findsOneWidget);
      expect(find.text('Miércoles 9 de diciembre'), findsOneWidget);
      expect(find.text('Jueves 10 de diciembre'), findsOneWidget);
      expect(find.text('Aprobadas por el profesor (2)'), findsOneWidget);
      expect(find.text('Rechazadas (1)'), findsOneWidget);
      expect(find.text('3 de 3 sesiones dictaminadas'), findsOneWidget);
    });
  });

  group('DictamenPorMateria (alumno, lenguaje simple)', () {
    testWidgets('caso real', (t) async {
      await _montar(
          t,
          DictamenPorMateria(
              justificante: Justificante.fromJson(_real),
              docentesPorClase: _docentes,
              vistaAlumno: true));
      expect(find.text('Estado por materia'), findsOneWidget);
      expect(find.text('1 de 2 materias ya aprobaron tu justificante'),
          findsOneWidget);
      expect(find.text('Falta que aprueben: Finanzas Corporativas'),
          findsOneWidget);
      expect(find.text('Ya aprobaron tu justificante (1)'), findsOneWidget);
      expect(find.text('Falta por aprobar (1)'), findsOneWidget);
      expect(find.text('Administración Estratégica aprobó tu justificante'),
          findsOneWidget);
      expect(
          find.text('Finanzas Corporativas: falta que el docente lo apruebe'),
          findsOneWidget);
      expect(find.textContaining('Aprobado el '), findsOneWidget);
      expect(find.text('Docente: Gustavo Ruiz González'), findsOneWidget);
      expect(find.textContaining('ictamen'), findsNothing);
      expect(find.textContaining('ictaminar'), findsNothing);
    });

    testWidgets('rechazada', (t) async {
      await _montar(
          t,
          DictamenPorMateria(
              vistaAlumno: true,
              justificante: Justificante.fromJson(_just('aprobado', [
                _ses('d1', 'c-fin', 'Finanzas Corporativas', '2026-12-08',
                    'rechazado',
                    comentario: 'Sin evidencia'),
              ]))));
      expect(find.text('No aprobaron tu justificante (1)'), findsOneWidget);
      expect(find.text('Finanzas Corporativas no aprobó tu justificante'),
          findsOneWidget);
      expect(
          find.text('Comentario del profesor: Sin evidencia'), findsOneWidget);
    });
  });

  group('Chip general del alumno', () {
    Future<void> chip(
        WidgetTester t, Map<String, dynamic> j, String texto) async {
      await _montar(
          t,
          Builder(
              builder: (c) => chipEstadoGeneral(c, Justificante.fromJson(j))));
      expect(find.text(texto), findsOneWidget, reason: texto);
    }

    testWidgets('textos por fase', (t) async {
      await chip(t, _real, 'Aprobado en 1 de 2 materias');
      await chip(
          t,
          _just(
              'pendiente',
              [
                _ses('d1', 'c', 'M', '2026-12-08', 'pendiente'),
              ],
              estado: 'pendiente'),
          'En revisión de Tutoría');
      await chip(
          t,
          _just(
              'aprobado',
              [
                _ses('d1', 'c', 'M', '2026-12-08', 'aplicado'),
                _ses('d2', 'd', 'N', '2026-12-08', 'aplicado'),
              ],
              estado: 'aplicado'),
          'Justificado');
      await chip(
          t,
          _just('aprobado', [
            _ses('d1', 'c', 'M', '2026-12-08', 'aplicado'),
            _ses('d2', 'd', 'N', '2026-12-08', 'rechazado'),
          ]),
          'Aprobado parcialmente');
      await chip(
          t,
          _just('aprobado', [
            _ses('d1', 'c', 'M', '2026-12-08', 'rechazado'),
          ]),
          'No aprobado');
      await chip(t, _just('rechazado', [], estado: 'rechazado'), 'Rechazado');
    });
  });

  group('Pantallas completas', () {
    testWidgets('alumno: tarjeta con chip, estado por materia y docentes',
        (t) async {
      _mocks();
      applyViewConfig(t, const Size(320, 640), 2.0);
      addTearDown(() => resetViewConfig(t));
      await t.pumpWidget(harnessApp(
          const JustificantesAlumnoScreen(userId: 'alu-1', embedded: true)));
      await pumpFrames(t);
      expect(t.takeException(), isNull);
      expect(find.text('Aprobado en 1 de 2 materias'), findsOneWidget);
      await t.scrollUntilVisible(find.text('Estado por materia'), 200,
          scrollable: find.byType(Scrollable).first);
      expect(find.textContaining('Docente: Gustavo'), findsOneWidget);
      // Filtro Pendientes ("En proceso") la incluye; Justificados no.
      await t.tap(find.text('Justificados'));
      await pumpFrames(t);
      expect(find.text('Sin justificantes en esta categoría'), findsOneWidget);
      await unmountTree(t);
    });

    testWidgets('detalle del tutor 320x640 x2.0 sin overflow y con docentes',
        (t) async {
      _mocks();
      applyViewConfig(t, const Size(320, 640), 2.0);
      addTearDown(() => resetViewConfig(t));
      await t.pumpWidget(harnessApp(JustificanteDetalleScreen(
          justificante: Justificante.fromJson(_real),
          modo: JustificanteModo.tutor)));
      await pumpFrames(t);
      expect(t.takeException(), isNull);
      await t.scrollUntilVisible(find.text('1 de 2 materias dictaminadas'), 200,
          scrollable: find.byType(Scrollable).first);
      await t.scrollUntilVisible(
          find.text('Docente: Daniela Rodríguez López'), 200,
          scrollable: find.byType(Scrollable).first);
      expect(t.takeException(), isNull);
      await unmountTree(t);
    });
  });

  testWidgets('DictamenPorMateria 320x640 x2.0 (ambas vistas)', (t) async {
    for (final alumno in [false, true]) {
      await _montar(
          t,
          DictamenPorMateria(
              justificante: Justificante.fromJson(_real),
              docentesPorClase: _docentes,
              vistaAlumno: alumno),
          size: const Size(320, 640),
          scale: 2.0);
      expect(t.takeException(), isNull);
    }
  });
}
