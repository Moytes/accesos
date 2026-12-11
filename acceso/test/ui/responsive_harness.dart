// Harness responsive de UI (Fase 0 del rediseño).
//
// Recorre una matriz de tamaños lógicos x escalas de texto, monta pantallas
// reales con ApiClient simulado (MockClient) y CAPTURA los desbordes
// (RenderFlex overflow) vía FlutterError.onError en lugar de fallar.
//
// Mecanismos (verificados contra el SDK instalado, Flutter 3.50):
// - Tamaño: tester.view.physicalSize + tester.view.devicePixelRatio = 1.0
//   (1 px físico = 1 px lógico).
// - Escala de texto: tester.platformDispatcher.textScaleFactorTestValue
//   (no deprecado en TestPlatformDispatcher; se limpia con
//   clearTextScaleFactorTestValue()).
//
// NO modifica código de pantallas. Se usa desde:
//   - responsive_baseline_test.dart  (genera baseline_report.md + test estricto)
//   - goldens_*_test.dart            (reutiliza fixtures y el montaje)
import 'dart:convert';
import 'dart:io';

import 'package:acceso/navigation/shells/alumno_shell.dart';
import 'package:acceso/navigation/shells/profesor_shell.dart';
import 'package:acceso/navigation/shells/tutor_shell.dart';
import 'package:acceso/screens/alumnos_materia.dart';
import 'package:acceso/screens/alumnos_riesgo_screen.dart';
import 'package:acceso/screens/anuncio_detalle_screen.dart';
import 'package:acceso/screens/temas_clase_screen.dart';
import 'package:acceso/screens/ficha_alumno_lectura_screen.dart';
import 'package:acceso/screens/materias.dart';
import 'package:acceso/screens/avisos_profesor_screen.dart';
import 'package:acceso/screens/clase_panel_screen.dart';
import 'package:acceso/screens/crear_anuncio_screen.dart';
import 'package:acceso/screens/detalle_asistencia_alumno_screen.dart';
import 'package:acceso/screens/grupos_screen.dart';
import 'package:acceso/screens/pedir_salon_screen.dart';
import 'package:acceso/screens/prediccion_alumno_screen.dart';
import 'package:acceso/screens/alumnos.dart';
import 'package:acceso/screens/calificaciones_screens.dart';
import 'package:acceso/screens/entradas_salidas.dart';
import 'package:acceso/screens/noticias_screen.dart';
import 'package:acceso/screens/notificaciones_screen.dart';
import 'package:acceso/screens/profile_screen.dart';
import 'package:acceso/screens/psicologia_agendar_screen.dart';
import 'package:acceso/screens/psicologia_screens.dart';
import 'package:acceso/service/psicologia_slots.dart';
import 'package:acceso/screens/asistencia_materia.dart';
import 'package:acceso/screens/asistencias_materias_screen.dart';
import 'package:acceso/screens/homeprofesor.dart';
import 'package:acceso/screens/iniciar_clase_lector_screen.dart';
import 'package:acceso/screens/justificantes_alumno_screen.dart';
import 'package:acceso/screens/justificantes_profesor_screen.dart';
import 'package:acceso/screens/justificantes_tutor_screen.dart';
import 'package:acceso/screens/qralumnos.dart';
import 'package:acceso/screens/tutor_screen.dart';
import 'package:acceso/service/api_client.dart';
import 'package:acceso/service/offline_cache_service.dart';
import 'package:acceso/service/offline_sync_queue_service.dart';
import 'package:acceso/theme/app_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─── Fuente realista (opcional) ─────────────────────────────────────────────

/// Fuente usada por el último [loadRobotoFromSdk]: 'Roboto (SDK)' o 'Ahem'.
String harnessFontName = 'Ahem';

/// Carga Roboto desde la caché del SDK de Flutter (bin/cache/artifacts/
/// material_fonts) para medir texto con anchos reales. Por defecto los tests
/// usan Ahem (cada glifo mide 1 em), que sobreestima mucho los desbordes.
/// Si no encuentra los archivos, se queda en Ahem. Devuelve true si cargó.
Future<bool> loadRobotoFromSdk() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return false;
  final dir = Directory('$root/bin/cache/artifacts/material_fonts');
  final files = <File>[
    for (final n in const [
      'roboto-regular.ttf',
      'roboto-medium.ttf',
      'roboto-bold.ttf',
      'roboto-italic.ttf',
    ])
      File('${dir.path}/$n'),
  ].where((f) => f.existsSync()).toList();
  if (files.isEmpty) return false;
  final loader = FontLoader('Roboto');
  for (final f in files) {
    loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  }
  await loader.load();
  harnessFontName = 'Roboto (SDK)';
  return true;
}
// --- Matriz de combinaciones ------------------------------------------------

/// Tamaños lógicos (ancho x alto) a recorrer.
const List<Size> kHarnessSizes = [
  Size(320, 568),
  Size(360, 800),
  Size(412, 915),
  Size(600, 960),
  Size(1024, 768),
];

/// Escalas de texto a recorrer.
const List<double> kHarnessScales = [1.0, 1.3, 2.0];

String sizeLabel(Size s) => '${s.width.toInt()}x${s.height.toInt()}';
String scaleLabel(double s) => s.toStringAsFixed(1);

// --- Datos de ejemplo por rol -----------------------------------------------

const String kAlumnoId = 'alu-1';
const String kProfesorId = 'prof-1';
const String kTutorId = 'tut-1';
const String kClaseId = 'clase-1';

/// Nombres deliberadamente largos para estresar el layout (peor caso realista).
const String kMateriaLarga = 'Programación de Dispositivos Móviles Avanzada';

final Map<String, dynamic> _datosAlumno = {
  'grupo': 'TI-401',
  'usuario': {'grupo_id': 'grp-1'},
  'materias': [
    {
      'id': kClaseId,
      'nombre': kMateriaLarga,
      'porcentaje': 92,
      'docente': 'Dra. Ana María Estrada Villalobos',
    },
    {
      'id': 'clase-2',
      'nombre': 'Bases de Datos',
      'porcentaje': 85,
      'docente': 'Mtro. Luis Pérez',
    },
    {
      'id': 'clase-3',
      'nombre': 'Ingeniería de Software',
      'porcentaje': 70,
      'docente': 'Mtra. Rosa Hernández',
    },
    {
      'id': 'clase-4',
      'nombre': 'Inglés',
      'porcentaje': 100,
      'docente': 'Mtro. John Smith',
    },
  ],
};

Map<String, dynamic> _sesionFx(
  String id,
  String claseId,
  String materia,
  String grupo,
  String fecha,
  String estado, {
  String? comentario,
}) =>
    {
      'id': id,
      'clase_id': claseId,
      'materia': materia,
      'grupo': grupo,
      'fecha_falta': fecha,
      'estado_profesor': estado,
      'profesor_id': kProfesorId,
      'profesor_comentario': comentario,
      'fecha_revision_profesor': null,
    };

/// JSON con el contrato real del backend (estado_tutor, users, detalles...).
final List<Map<String, dynamic>> _justificantes = [
  {
    'id': 'j-1',
    'alumno_id': 'a-1',
    'user_id': kAlumnoId,
    'titulo': 'Justificante por cita médica en el hospital general',
    'asunto': 'Cita médica programada con especialista en traumatología.',
    'imagen_url': null,
    'estado_tutor': 'pendiente',
    'tutor_id': null,
    'tutor_comentario': null,
    'tutor_nombre': null,
    'fecha_envio': '2026-11-22T10:00:00Z',
    'fecha_revision': null,
    'clases_ids': '$kClaseId,clase-2',
    'fechas_faltas': '2026-11-20,2026-11-21',
    'clase_id': kClaseId,
    'estado': 'pendiente',
    'users': {
      'nombre': 'María Fernanda López Hernández',
      'matricula': '2021000123',
      'grupo': 'TI-401',
      'correo': 'maria.lopez@uteq.edu.mx',
    },
    'detalles': [
      _sesionFx(
          'd-1', kClaseId, kMateriaLarga, 'TI-401', '2026-11-20', 'pendiente'),
      _sesionFx('d-2', 'clase-2', 'Bases de Datos', 'TI-401', '2026-11-21',
          'pendiente'),
    ],
  },
  {
    'id': 'j-2',
    'alumno_id': 'a-2',
    'user_id': 'alu-2',
    'titulo': 'Trámite oficial',
    'asunto': 'Trámite de visa.',
    'imagen_url': null,
    'estado_tutor': 'aprobado',
    'tutor_id': kTutorId,
    'tutor_comentario': 'Aprobado con evidencia.',
    'tutor_nombre': 'Roberto Sánchez',
    'fecha_envio': '2026-11-11T09:00:00Z',
    'fecha_revision': '2026-11-11T15:00:00Z',
    'clases_ids': kClaseId,
    'fechas_faltas': '2026-11-10',
    'clase_id': kClaseId,
    'estado': 'aplicado',
    'users': {
      'nombre': 'Carlos Alberto Ramírez',
      'matricula': '2021000456',
      'grupo': 'TI-401',
      'correo': 'carlos.ramirez@uteq.edu.mx',
    },
    'detalles': [
      _sesionFx(
          'd-3', kClaseId, kMateriaLarga, 'TI-401', '2026-11-10', 'aplicado',
          comentario: 'Justificado.'),
    ],
    'clases_del_profesor': [
      {'clase_id': kClaseId, 'nombre': kMateriaLarga, 'grupo': 'TI-401'},
    ],
  },
  {
    'id': 'j-3',
    'alumno_id': 'a-3',
    'user_id': 'alu-3',
    'titulo': 'Incapacidad médica',
    'asunto': 'Reposo por infección respiratoria durante tres días.',
    'imagen_url': null,
    'estado_tutor': 'aprobado',
    'tutor_id': kTutorId,
    'tutor_comentario': 'Incapacidad verificada.',
    'tutor_nombre': 'Roberto Sánchez',
    'fecha_envio': '2026-11-24T08:00:00Z',
    'fecha_revision': '2026-11-24T16:30:00Z',
    'clases_ids': '$kClaseId,clase-2,clase-9',
    'fechas_faltas': '2026-11-23,2026-11-24,2026-11-25',
    'clase_id': kClaseId,
    'estado': 'aprobado',
    'users': {
      'nombre': 'Luis Ángel Torres Mendoza',
      'matricula': '2021000789',
      'grupo': 'TI-401',
      'correo': 'luis.torres@uteq.edu.mx',
    },
    'detalles': [
      _sesionFx(
          'd-4', kClaseId, kMateriaLarga, 'TI-401', '2026-11-23', 'pendiente'),
      _sesionFx('d-5', 'clase-2', 'Bases de Datos', 'TI-401', '2026-11-24',
          'pendiente'),
      // Sesión de OTRO profesor: no debe verla el profesor de kProfesorId.
      _sesionFx('d-6', 'clase-9', 'Química Orgánica', 'TI-401', '2026-11-25',
          'pendiente'),
    ],
    'clases_del_profesor': [
      {'clase_id': kClaseId, 'nombre': kMateriaLarga, 'grupo': 'TI-401'},
      {'clase_id': 'clase-2', 'nombre': 'Bases de Datos', 'grupo': 'TI-401'},
    ],
  },
];

/// Lo que devuelve el endpoint del profesor: solo justificantes avalados.
List<Map<String, dynamic>> get _justificantesProfesor => [
      for (final j in _justificantes)
        if (j['estado_tutor'] == 'aprobado') j,
    ];

// --- MockClient por rutas ---------------------------------------------------

http.Response _json(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// true: las rutas de datos añadidas desde la Fase 4 (noticias, salones,
/// anuncios de profesor, clases de hoy, etc.) responden `[]`, como cuando se
/// generaron los goldens de línea base de los roles que no se rediseñan.
bool harnessDatosLegacy = false;

/// Respuesta de ejemplo de GET /academico/tutores/{id}/alertas-faltas
/// (7 alumnos en 2 grupos, ordenados por % ascendente, nombres largos).
final List<Map<String, dynamic>> kAlertasFaltasEjemplo = [
  for (final (i, a) in [
    ('Juan Sebastián Hernández de la Cruz Villaseñor', 'TI-401', 52.5),
    ('María Fernanda López Hernández', 'TI-402', 58.0),
    ('Luis Ángel Pérez Gómez', 'TI-401', 63.3),
    ('Ana Sofía Ramírez Ortega', 'TI-401', 70.0),
    ('Carlos Eduardo Mendoza Ruiz', 'TI-402', 74.1),
    ('Valeria Guadalupe Torres Aguilar', 'TI-401', 77.8),
    ('Diego Armando Castillo Núñez', 'TI-402', 79.0),
  ].indexed)
    {
      'id': 'riesgo-$i',
      'nombre': a.$1,
      'matricula': '20210${100 + i}',
      'grupo': a.$2,
      'porcentaje_global': a.$3,
      'total_sesiones': 40,
      'faltas': 8 + i,
      'retardos': 2,
      'materias_en_riesgo': [
        {
          'clase_id': kClaseId,
          'materia': kMateriaLarga,
          'porcentaje': a.$3 - 5,
          'faltas': 5,
        },
      ],
    },
];

/// Respuestas de ejemplo para los endpoints que usan las pantallas del harness.
/// Todo lo no reconocido responde `[]` (igual que el resto de pruebas del repo).
/// Fecha ISO (yyyy-MM-dd) a [dias] días de hoy (datos de ejemplo que no caducan).
String _isoEnDias(int dias) {
  final n = DateTime.now();
  final d = DateTime(n.year, n.month, n.day + dias);
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

Future<http.Response> harnessHandler(http.Request req) async {
  final path = req.url.path.replaceFirst(RegExp(r'^.*?/api'), '');
  bool m(String pattern) => RegExp(pattern).hasMatch(path);

  if (req.method == 'POST' && m(r'^/qr/generate$')) {
    return _json({
      'codigo': 'CP-QR-EJEMPLO-0123456789',
      'expira_at': DateTime.now()
          .add(const Duration(minutes: 3))
          .toUtc()
          .toIso8601String(),
    }, 201);
  }
  if (req.method == 'POST' && m(r'^/qr/inicio-clase$')) {
    return _json({
      'id': 'ic-1',
      'codigo': 'PIN_123456_a1b2c3d4',
      'codigo_numerico': '123456',
      'expira_at': DateTime.now()
          .add(const Duration(minutes: 5))
          .toUtc()
          .toIso8601String(),
      'segundos_vigencia': 300,
      'clase_id': kClaseId,
      'materia': kMateriaLarga,
      'grupo': 'TI-401',
    }, 201);
  }
  if (m(r'/no-leidos-count$') ||
      m(r'/pendientes-count$') ||
      m(r'^/justificantes/materia/[^/]+/count$')) {
    return _json({'count': 3});
  }
  if (m(r'^/academico/estudiantes/[^/]+/datos$')) return _json(_datosAlumno);
  if (m(r'^/academico/profesores/[^/]+/materias$')) {
    return _json([
      {'id': 'mat-1', 'nom_mat': kMateriaLarga},
      {'id': 'mat-2', 'nom_mat': 'Bases de Datos'},
      {'id': 'mat-3', 'nom_mat': 'Ingeniería de Software'},
    ]);
  }
  if (m(r'^/academico/tutores/[^/]+/grupos$')) {
    return _json([
      {'grupo': 'TI-401'},
      {'grupo': 'TI-402'},
    ]);
  }
  if (m(r'^/academico/tutores/[^/]+/alertas-faltas$')) {
    return _json(kAlertasFaltasEjemplo);
  }
  if (m(r'^/academico/alumnos/[^/]+/clases/[^/]+/estadisticas$')) {
    return _json({
      'total': 40,
      'presentes': 34,
      'faltas': 4,
      'retardos': 2,
      'justificados': 1,
    });
  }
  if (m(r'^/academico/alumnos/[^/]+/clases/[^/]+/inasistencias$')) {
    return _json([
      {'fecha': '2026-11-03T08:00:00Z', 'estado': 'falta'},
      {'fecha': '2026-11-10T08:00:00Z', 'estado': 'falta'},
      {'fecha': '2026-11-17T08:00:00Z', 'estado': 'falta'},
    ]);
  }
  if (m(r'^/academico/clases/[^/]+/asistencias-tabla$')) {
    final alumnos = [
      for (var i = 1; i <= 8; i++)
        {
          'id': 'a$i',
          'nombre': i == 1
              ? 'María Fernanda López Hernández de la Cruz'
              : 'Alumno de Ejemplo $i',
          'matricula': '20210001$i',
        },
    ];
    final fechas = [
      for (var d = 1; d <= 10; d++) '2026-11-${d.toString().padLeft(2, '0')}',
    ];
    const estados = ['presente', 'falta', 'retardo', 'justificado'];
    return _json({
      'alumnos': alumnos,
      'fechas': fechas,
      'asistencias': {
        for (var i = 1; i <= 8; i++)
          'a$i': {
            for (var d = 0; d < fechas.length; d++)
              fechas[d]: estados[(i + d) % estados.length],
          },
      },
    });
  }
  if (m(r'^/justificantes/alumno/[^/]+/faltas-agrupadas$')) {
    return _json([]);
  }
  if (m(r'^/justificantes/profesor/[^/]+/aprobados$')) {
    return _json(_justificantesProfesor);
  }
  if (m(r'^/justificantes/(alumno|tutor)/[^/]+$')) {
    return _json(_justificantes);
  }
  if (m(r'^/academico/materias/[^/]+/grupos$') && !harnessDatosLegacy) {
    return _json([
      for (var i = 1; i <= 2; i++)
        {
          'clase_id': i == 1 ? kClaseId : 'clase-g$i',
          'grupo': 'TI-40$i',
          'total_alumnos': 28,
          'periodo': 'Sep-Dic 2026',
          'horario':
              'Lun 08:00-09:40, Mié 10:00-11:40 (Laboratorio de cómputo 2)',
          'salon_hoy': i == 2 ? 'B-305 (Aula magna del edificio B)' : '',
        },
    ]);
  }
  if (m(r'^/academico/profesores/[^/]+/clases-hoy$') && !harnessDatosLegacy) {
    return _json([
      {
        'clase_id': kClaseId,
        'clase_horario_id': 'ch-1',
        'materia_nombre': kMateriaLarga,
        'grupo_codigo': 'TI-401',
        'hora_inicio': '08:00',
        'hora_fin': '09:40',
        'salon_fijo_nombre': 'Laboratorio de cómputo 2',
      },
      {
        'clase_id': 'clase-2',
        'clase_horario_id': 'ch-2',
        'materia_nombre': 'Bases de Datos',
        'grupo_codigo': 'TI-402',
        'hora_inicio': '10:00',
        'hora_fin': '11:40',
      },
    ]);
  }
  if (m(r'^/salones/profesor/[^/]+/activas$') && !harnessDatosLegacy) {
    return _json([
      {
        'id': 'res-1',
        'clase_id': kClaseId,
        'estado': 'en_curso',
        'salon_numero': 'B-204',
        'salon_nombre': 'Laboratorio de cómputo 2',
      },
    ]);
  }
  if (m(r'^/salones/estado$') && !harnessDatosLegacy) {
    return _json([
      for (var i = 1; i <= 3; i++)
        {
          'id': 'sal-$i',
          'numero': 'B-20$i',
          'nombre': 'Laboratorio de cómputo número $i',
          'edificio': 'Edificio B',
          'ocupado': i == 2,
          'disponible': i != 2,
          'capacidad': 30 + i,
        },
    ]);
  }
  if (m(r'^/anuncios/profesor/[^/]+$') && !harnessDatosLegacy) {
    return _json([
      for (var i = 1; i <= 3; i++)
        {
          'id': 'an-p$i',
          'profesor_id': kProfesorId,
          'materia_id': 'mat-1',
          'clase_id': kClaseId,
          'grupo': 'TI-401',
          'materia_nombre': kMateriaLarga,
          'titulo': 'Aviso del profesor número $i con un título bastante largo',
          'mensaje': 'Mensaje de ejemplo del aviso del profesor.',
          'tipo': i.isEven ? 'tarea' : 'examen',
          'total_leidos': 14,
          'fecha_creacion': '2026-11-26T10:00:00Z',
          'updated_at': '2026-11-26T10:00:00Z',
        },
    ]);
  }
  if (m(r'^/academico/clases/[^/]+/temas$') && !harnessDatosLegacy) {
    return _json([
      {
        'id': 't-1',
        'fecha': '2026-11-03',
        'unidad': 1,
        'tema': 'Introducción a Flutter y arquitectura de widgets'
      },
      {
        'id': 't-2',
        'fecha': '2026-11-10',
        'unidad': 2,
        'tema': 'Manejo de estado'
      },
    ]);
  }
  if (m(r'^/academico/alumnos/[^/]+/clases/[^/]+/prediccion$') &&
      !harnessDatosLegacy) {
    return _json({
      'success': true,
      'alumno': {'nombre': 'María Fernanda López Hernández de la Cruz'},
      'fechas': [
        for (var d = 1; d <= 12; d++) '2026-11-${d.toString().padLeft(2, '0')}'
      ],
      'asistencias': [
        for (var d = 1; d <= 12; d++) d % 5 == 0 ? 'falta' : 'presente',
      ],
      'estadisticas': {
        'totalClases': 12,
        'totalPresentes': 10,
        'totalFaltas': 2,
        'porcentajeAsistencia': 83.3,
        'rachaActual': 4,
        'mejorRacha': 6,
        'tendencia':
            'Estable con riesgo moderado de reprobar por inasistencias',
      },
      'patronSemanal': {
        'Lunes': 90.0,
        'Martes': 80.0,
        'Miércoles': 70.0,
        'Jueves': 85.0,
        'Viernes': 60.0
      },
    });
  }
  if (m(r'^/academico/grupos/[^/]+/materias$') && !harnessDatosLegacy) {
    return _json([
      for (var i = 1; i <= 3; i++)
        {
          'id': i == 1 ? kClaseId : 'clase-t$i',
          'nombre': i == 1 ? kMateriaLarga : 'Materia del grupo número $i',
          'profesor_nombre': 'Dra. Ana María Estrada Villalobos',
          'horario':
              'Lun 08:00-09:40, Mié 10:00-11:40 (Laboratorio de cómputo 2)',
          'salon_hoy': i == 2 ? 'B-305 (Aula magna del edificio B)' : '',
        },
    ]);
  }
  if (m(r'^/anuncios/alumno/[^/]+$')) {
    return _json([
      for (var i = 1; i <= 4; i++)
        {
          'id': 'an-$i',
          'profesor_id': kProfesorId,
          'materia_id': 'mat-1',
          'clase_id': kClaseId,
          'grupo': 'TI-401',
          'materia_nombre': kMateriaLarga,
          'profesor_nombre': 'Dra. Ana María Estrada Villalobos',
          'titulo': 'Examen parcial unidad $i el próximo viernes por la mañana',
          'mensaje':
              'Repasen arquitectura Flutter, manejo de estado y consumo REST.',
          'tipo': i.isEven ? 'tarea' : 'examen',
          'total_leidos': 14,
          'leido': i > 3,
          'fecha_creacion': '2026-11-26T10:00:00Z',
          'updated_at': '2026-11-26T10:00:00Z',
        },
    ]);
  }
  if (m(r'^/academico/horarios/semana$')) {
    return _json([
      for (var d = 1; d <= 5; d++)
        {
          'id': 'h-$d',
          'clase_id': kClaseId,
          'dia_semana': d,
          'hora_inicio': '08:00',
          'hora_fin': '09:40',
          'materia_nombre': kMateriaLarga,
          'grupo_codigo': 'TI-401',
          'profesor_nombre': 'Dra. Ana María Estrada Villalobos',
          'salon_numero': 'B-204',
          'salon_nombre': 'Laboratorio de cómputo 2',
        },
    ]);
  }
  if (m(r'^/calificaciones/kardex/[^/]+$')) {
    return _json([
      for (var i = 1; i <= 4; i++)
        {
          'materia_nombre': i == 1 ? kMateriaLarga : 'Materia $i',
          'parcial': i,
          'calificacion': 7.5 + i / 2,
          'nivel': ['AU', 'DE', 'SA', 'NA'][i % 4],
        },
    ]);
  }
  if (m(r'^/psicologia/citas/alumno/[^/]+$')) {
    return _json([
      {
        'id': 'cita-1',
        'psicologo_id': 'psi-1',
        'estado': 'agendada',
        'fecha': _isoEnDias(3),
        'hora_inicio': '10:00:00',
        'hora_fin': '10:50:00',
        'motivo': 'Ansiedad por exámenes',
        'psicologo_nombre': 'Dra. Ana Patricia Ruiz Domínguez',
        'psicologo_correo': 'ana.ruiz@uteq.edu.mx',
      },
      {
        'id': 'cita-2',
        'psicologo_id': 'psi-2',
        'estado': 'completada',
        'fecha': _isoEnDias(-38),
        'hora_inicio': '09:00:00',
        'hora_fin': '09:50:00',
        'psicologo_nombre': 'Dr. Beto Salinas',
        'psicologo_correo': 'beto.salinas@uteq.edu.mx',
      },
      {
        'id': 'cita-3',
        'psicologo_id': 'psi-1',
        'estado': 'cancelada',
        'fecha': _isoEnDias(-10),
        'hora_inicio': '11:00:00',
        'hora_fin': '11:50:00',
        'motivo_cancelacion': 'Cancelada por el estudiante',
        'psicologo_nombre': 'Dra. Ana Patricia Ruiz Domínguez',
      },
    ]);
  }
  if (m(r'^/psicologia/citas/psicologo/[^/]+$')) {
    return _json([
      {
        'id': 'ag-1',
        'alumno_id': kAlumnoId,
        'estado': 'agendada',
        'fecha': _isoEnDias(0),
        'hora_inicio': '16:00:00',
        'hora_fin': '16:50:00',
        'motivo': 'Motivo-confidencial-1',
        'alumno_nombre': 'María Fernanda López Hernández de la Cruz',
        'alumno_matricula': '2021000123',
        'alumno_grupo': 'TI-401',
      },
      {
        'id': 'ag-2',
        'alumno_id': 'alu-2',
        'estado': 'agendada',
        'fecha': _isoEnDias(0),
        'hora_inicio': '17:00:00',
        'hora_fin': '17:50:00',
        'alumno_nombre': 'Carlos Pérez',
        'alumno_matricula': '2021000456',
        'alumno_grupo': 'TI-402',
      },
      {
        'id': 'ag-3',
        'alumno_id': 'alu-3',
        'estado': 'agendada',
        'fecha': _isoEnDias(1),
        'hora_inicio': '09:00:00',
        'hora_fin': '09:50:00',
        'alumno_nombre': 'Lucía Torres',
        'alumno_matricula': '2022000789',
      },
      {
        'id': 'ag-4',
        'alumno_id': 'alu-4',
        'estado': 'completada',
        'fecha': _isoEnDias(-5),
        'hora_inicio': '10:00:00',
        'hora_fin': '10:50:00',
        'alumno_nombre': 'Jorge Ramírez',
        'alumno_matricula': '2020000321',
      },
    ]);
  }
  if (m(r'^/psicologia/disponibilidad$')) {
    return _json([
      {
        'psicologo_id': 'psi-1',
        'nombre': 'Dra. Ana Patricia Ruiz Domínguez',
        'correo': 'ana.ruiz@uteq.edu.mx',
        'disponibilidad': [
          {
            'id': 'b-1',
            'dia_semana': 1,
            'hora_inicio': '09:00:00',
            'hora_fin': '13:00:00'
          },
          {
            'id': 'b-2',
            'dia_semana': 3,
            'hora_inicio': '15:00:00',
            'hora_fin': '18:00:00'
          },
          {
            'id': 'b-3',
            'dia_semana': 5,
            'hora_inicio': '09:00:00',
            'hora_fin': '12:00:00'
          },
        ],
      },
      {
        'psicologo_id': 'psi-2',
        'nombre': 'Dr. Beto Salinas',
        'correo': 'beto.salinas@uteq.edu.mx',
        'disponibilidad': [
          {
            'id': 'b-4',
            'dia_semana': 2,
            'hora_inicio': '10:00:00',
            'hora_fin': '14:00:00'
          },
        ],
      },
    ]);
  }
  if (m(r'^/noticias$') && !harnessDatosLegacy) {
    return _json([
      for (var i = 1; i <= 3; i++)
        {
          'id': 'n-$i',
          'titulo':
              'Noticia institucional número $i con un título bastante largo',
          'contenido': 'Contenido de la noticia de ejemplo para la prueba.',
          'resumen': 'Resumen de la noticia de ejemplo.',
          'categoria': 'general',
          'created_at': '2026-11-20T10:00:00Z',
        },
    ]);
  }
  if (m(r'^/access$')) {
    return _json([
      for (var i = 1; i <= 4; i++)
        {
          'id': 'ac-$i',
          'tipo': i.isEven ? 'salida' : 'entrada',
          'zona_nombre': 'Acceso principal del edificio de laboratorios',
          'fecha': '2026-11-2${i}T08:00:00Z',
          'created_at': '2026-11-2${i}T08:00:00Z',
          'user_nombre': 'María Fernanda López',
          'resultado': 'permitido',
        },
    ]);
  }
  if (m(r'^/auth/me$')) {
    return _json({
      'id': kAlumnoId,
      'nombre': 'María Fernanda López Hernández de la Cruz',
      'correo': 'maria.fernanda.lopez.hernandez@universidad.edu.mx',
      'rol': 'alumno',
      'roles': ['alumno'],
      'matricula': '2021000123',
      'grupo': 'TI-401',
    });
  }
  if (m(r'^/auth/sesiones$')) return _json([]);
  if (m(r'^/users/[^/]+$')) {
    return _json({
      'id': kAlumnoId,
      'nombre': 'María Fernanda López Hernández',
      'rol': 'alumno',
      'roles': ['alumno'],
      'matricula': '2021000123',
      'grupo': 'TI-401',
    });
  }
  return http.Response('[]', 200,
      headers: {'content-type': 'application/json; charset=utf-8'});
}

/// Instala servicios simulados (HTTP, caché en memoria, sin cola offline).
void setUpHarnessServices() {
  SharedPreferences.setMockInitialValues({});
  OfflineCacheService().configureForTest(memoryOnly: true);
  OfflineSyncQueueService().configureForTest(rootDir: null);
  ApiClient().configureForTest(
    token: 'token-de-prueba',
    httpClient: MockClient(harnessHandler),
  );
}

void tearDownHarnessServices() {
  ApiClient().configureForTest(httpClient: null);
  OfflineCacheService().configureForTest(rootDir: null, memoryOnly: false);
}

// --- Catálogo de pantallas --------------------------------------------------

class HarnessScreen {
  const HarnessScreen(this.id, this.rol, this.build);

  /// Identificador legible (columna "pantalla" del reporte).
  final String id;
  final String rol;
  final Widget Function() build;
}

/// Pantallas de inicio de los 3 roles a rediseñar + pantallas principales
/// montables con mocks.
List<HarnessScreen> harnessScreens() => [
      HarnessScreen(
        'Inicio Alumno (AsistenciasScreen)',
        'alumno',
        () => const AsistenciasScreen(
          userId: kAlumnoId,
          nombre: 'María Fernanda López Hernández',
        ),
      ),
      HarnessScreen(
        'Inicio Profesor (ProfessorDashboard)',
        'profesor',
        () => const ProfessorDashboard(
          userId: kProfesorId,
          nombre: 'Dra. Ana María Estrada Villalobos',
          rol: 'Profesor',
        ),
      ),
      HarnessScreen(
        'Inicio Tutor (TutorScreen)',
        'tutor',
        () => const TutorScreen(
          userId: kTutorId,
          nombre: 'Mtro. Roberto Sánchez Gómez',
        ),
      ),
      HarnessScreen(
        'Asistencia por materia (AsistenciaMateriaScreen)',
        'alumno',
        () => const AsistenciaMateriaScreen(
          materiaNombre: kMateriaLarga,
          porcentaje: 85,
          grupo: 'TI-401',
          userId: kAlumnoId,
          claseId: kClaseId,
        ),
      ),
      HarnessScreen(
        'Tabla de asistencias Profesor (AsistenciasMateriasScreen)',
        'profesor',
        () => const AsistenciasMateriasScreen(
          claseId: kClaseId,
          nombreMateria: kMateriaLarga,
          grupo: 'TI-401',
        ),
      ),
      HarnessScreen(
        'Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen)',
        'tutor',
        () => const AsistenciasMateriasScreen(
          claseId: kClaseId,
          nombreMateria: kMateriaLarga,
          grupo: 'TI-401',
          soloLectura: true,
        ),
      ),
      HarnessScreen(
        'Justificantes Alumno (JustificantesAlumnoScreen)',
        'alumno',
        () => const JustificantesAlumnoScreen(userId: kAlumnoId),
      ),
      HarnessScreen(
        'Justificantes Tutor (JustificantesTutorScreen)',
        'tutor',
        () => const JustificantesTutorScreen(tutorId: kTutorId),
      ),
      HarnessScreen(
        'Justificantes Profesor (JustificantesProfesorScreen)',
        'profesor',
        () => const JustificantesProfesorScreen(
          profesorId: kProfesorId,
          materiaNombre: kMateriaLarga,
          grupo: 'TI-401',
          claseId: kClaseId,
        ),
      ),
      ..._alumnoExtraScreens(),
      ..._profesorExtraScreens(),
      ..._tutorExtraScreens(),
      ..._psicologiaExtraScreens(),
      ..._internasAppTopBarScreens(),
      HarnessScreen(
        'QR del alumno (QRScreen)',
        'alumno',
        () => const QRScreen(userId: kAlumnoId),
      ),
      HarnessScreen(
        'Profesor: Iniciar en el lector (IniciarClaseLectorScreen)',
        'profesor',
        () => const IniciarClaseLectorScreen(
          claseId: kClaseId,
          nombreMateria: kMateriaLarga,
          grupo: 'TI-401',
        ),
      ),
    ];

// --- Montaje de la app de prueba --------------------------------------------

/// MaterialApp equivalente al de main.dart (tema + localización es-MX).
Widget harnessApp(Widget home) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('es', 'MX'), Locale('en', 'US')],
      home: home,
    );

/// Fija tamaño lógico y escala de texto. Devuelve la función de restauración.
void applyViewConfig(WidgetTester tester, Size size, double scale) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
}

void resetViewConfig(WidgetTester tester) {
  tester.view.reset();
  tester.platformDispatcher.clearTextScaleFactorTestValue();
}

/// Avanza frames sin `pumpAndSettle` (QR tiene Timer periódico y no "asienta").
Future<void> pumpFrames(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// Desmonta el árbol (cancela timers/listeners de las pantallas).
Future<void> unmountTree(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 50));
}

// --- Captura de desbordes ---------------------------------------------------

class OverflowFinding {
  OverflowFinding({
    required this.widget,
    required this.location,
    required this.pixels,
    required this.side,
  });

  /// Tipo de widget causante (p. ej. Row, Column, Flex).
  final String widget;

  /// `lib/screens/x.dart:123` (relativo al paquete) o `?` si no se pudo extraer.
  final String location;
  final double pixels;
  final String side;

  String get key => '$widget @ $location';

  @override
  String toString() => '$key (${pixels.toStringAsFixed(2)} px, $side)';
}

class ProbeResult {
  final List<OverflowFinding> overflows = [];

  /// Otras excepciones (no overflow): primera línea del mensaje.
  final List<String> otherErrors = [];

  bool get ok => overflows.isEmpty;
}

final RegExp _overflowRe =
    RegExp(r'overflowed by ([\d.]+) pixels? on the (\w+)');
final RegExp _widgetRe =
    RegExp(r'error-causing widget was:\s*\n\s*([^\n]+)\n\s*([^\n]+)');
final RegExp _libLocRe = RegExp(r'(lib/[^\s:]+\.dart):(\d+)');

void _recordError(FlutterErrorDetails d, ProbeResult res, Set<String> seen) {
  final text = d.exceptionAsString();
  // El nodo de diagnóstico de los detalles incluye "error-causing widget".
  final deep = d.toDiagnosticsNode().toStringDeep();
  final ov = _overflowRe.firstMatch(text);
  if (ov != null || text.contains('overflowed')) {
    final wm = _widgetRe.firstMatch(deep);
    final widgetName = wm?.group(1)?.trim() ?? '?';
    // Ubicación (archivo:línea) en lib/ donde se creó el widget.
    final loc =
        _libLocRe.firstMatch((wm?.group(2) ?? '').replaceAll('\\', '/'));
    final finding = OverflowFinding(
      widget: widgetName,
      location: loc == null ? '?' : '${loc.group(1)}:${loc.group(2)}',
      pixels: double.tryParse(ov?.group(1) ?? '') ?? 0,
      side: ov?.group(2) ?? '?',
    );
    if (seen.add('${finding.key}|${finding.pixels}|${finding.side}')) {
      res.overflows.add(finding);
    }
  } else {
    final first = text.split('\n').first.trim();
    if (seen.add('other|$first')) res.otherErrors.add(first);
  }
}

/// Monta [screen] con la combinación dada, captura desbordes y desmonta.
/// No falla por overflow ni por otras excepciones (quedan en el resultado).
Future<ProbeResult> probeScreen(
  WidgetTester tester,
  HarnessScreen screen,
  Size size,
  double scale,
) async {
  final res = ProbeResult();
  final seen = <String>{};
  final previous = FlutterError.onError;
  FlutterError.onError = (d) => _recordError(d, res, seen);
  try {
    applyViewConfig(tester, size, scale);
    await tester.pumpWidget(harnessApp(screen.build()));
    await pumpFrames(tester);
    // Excepciones no pasadas por onError (poco comunes).
    final pending = tester.takeException();
    if (pending != null) {
      res.otherErrors.add(pending.toString().split('\n').first);
    }
    await unmountTree(tester);
  } finally {
    FlutterError.onError = previous;
    resetViewConfig(tester);
  }
  return res;
}

// --- Reporte ----------------------------------------------------------------

class ComboResult {
  ComboResult(this.screen, this.size, this.scale, this.result);
  final HarnessScreen screen;
  final Size size;
  final double scale;
  final ProbeResult result;
}

String buildBaselineReport(List<ComboResult> all) {
  final b = StringBuffer();
  final total = all.length;
  final withOverflow = all.where((c) => !c.result.ok).length;
  final totalFindings =
      all.fold<int>(0, (s, c) => s + c.result.overflows.length);

  b.writeln('# Línea base de desbordes (Fase 0 - rediseño UI)');
  b.writeln();
  b.writeln('Generado por `test/ui/responsive_baseline_test.dart` '
      '(harness: `test/ui/responsive_harness.dart`). '
      'Documenta el estado ACTUAL, antes de rediseñar.');
  b.writeln();
  b.writeln('- Tamaños lógicos: ${kHarnessSizes.map(sizeLabel).join(', ')}');
  b.writeln('- Escalas de texto: ${kHarnessScales.map(scaleLabel).join(', ')}');
  b.writeln('- Mecanismo: `tester.view.physicalSize` (DPR 1.0) + '
      '`tester.platformDispatcher.textScaleFactorTestValue`.');
  b.writeln('- Datos: MockClient con datos de ejemplo por rol '
      '(nombres largos a propósito). Fuente de medición: $harnessFontName '
      '(con Ahem cada glifo mide 1 em y los desbordes se sobreestiman).');
  b.writeln();
  b.writeln('**Combinaciones: $total. Con overflow: $withOverflow. '
      'Hallazgos únicos por combinación (suma): $totalFindings.**');
  b.writeln();
  b.writeln(
      'Para regenerar: `flutter test test/ui/responsive_baseline_test.dart`.');
  b.writeln();

  // Matriz resumida.
  b.writeln('## Resumen (n.º de desbordes; OK = 0) por pantalla x tamaño');
  b.writeln();
  b.writeln('Cada celda: escala 1.0 / 1.3 / 2.0.');
  b.writeln();
  b.writeln('| Pantalla | ${kHarnessSizes.map(sizeLabel).join(' | ')} |');
  b.writeln('|---|${List.filled(kHarnessSizes.length, '---').join('|')}|');
  final screens = <HarnessScreen>[];
  for (final c in all) {
    if (!screens.contains(c.screen)) screens.add(c.screen);
  }
  String cell(ComboResult? c) =>
      c == null ? '-' : (c.result.ok ? 'OK' : '${c.result.overflows.length}');
  for (final s in screens) {
    final cells = <String>[];
    for (final size in kHarnessSizes) {
      final parts = <String>[];
      for (final sc in kHarnessScales) {
        final c =
            all.where((x) => x.screen == s && x.size == size && x.scale == sc);
        parts.add(cell(c.isEmpty ? null : c.first));
      }
      cells.add(parts.join(' / '));
    }
    b.writeln('| ${s.id} | ${cells.join(' | ')} |');
  }
  b.writeln();

  // Detalle por pantalla.
  b.writeln('## Hallazgos únicos por pantalla (peor caso)');
  b.writeln();
  for (final s in screens) {
    final mine = all.where((c) => c.screen == s).toList();
    final byKey = <String, List<ComboResult>>{};
    final worst = <String, double>{};
    for (final c in mine) {
      for (final f in c.result.overflows) {
        byKey.putIfAbsent(f.key, () => []).add(c);
        if (f.pixels > (worst[f.key] ?? 0)) worst[f.key] = f.pixels;
      }
    }
    final others = <String>{for (final c in mine) ...c.result.otherErrors};
    b.writeln('### ${s.id} (rol: ${s.rol})');
    b.writeln();
    if (byKey.isEmpty && others.isEmpty) {
      b.writeln('Sin desbordes en ${mine.length} combinaciones.');
      b.writeln();
      continue;
    }
    if (byKey.isNotEmpty) {
      b.writeln('| Widget @ ubicación | Máx. px | Combinaciones afectadas |');
      b.writeln('|---|---|---|');
      final keys = byKey.keys.toList()
        ..sort((a, c) => (worst[c] ?? 0).compareTo(worst[a] ?? 0));
      for (final k in keys) {
        final combos = byKey[k]!;
        final shown = combos
            .take(6)
            .map((c) => '${sizeLabel(c.size)}@${scaleLabel(c.scale)}')
            .join(', ');
        final more = combos.length > 6 ? ' (+${combos.length - 6} más)' : '';
        b.writeln('| `$k` | ${worst[k]!.toStringAsFixed(1)} | '
            '${combos.length}/${mine.length}: $shown$more |');
      }
      b.writeln();
    }
    if (others.isNotEmpty) {
      b.writeln('Otras excepciones (no overflow):');
      for (final o in others) {
        b.writeln('- $o');
      }
      b.writeln();
    }
  }

  // Tabla completa.
  b.writeln('## Tabla completa pantalla x tamaño x escala');
  b.writeln();
  b.writeln('| Pantalla | Tamaño | Escala | Resultado | Detalle |');
  b.writeln('|---|---|---|---|---|');
  for (final c in all) {
    final status =
        c.result.ok ? 'OK' : 'overflow (${c.result.overflows.length})';
    final detail = c.result.overflows
        .map((f) => '`${f.key}` ${f.pixels.toStringAsFixed(0)}px')
        .join('<br>');
    b.writeln(
        '| ${c.screen.id} | ${sizeLabel(c.size)} | ${scaleLabel(c.scale)} '
        '| $status | $detail |');
  }
  return b.toString();
}

void writeReport(String path, String content) {
  final f = File(path);
  f.parent.createSync(recursive: true);
  f.writeAsStringSync(content, flush: true);
  debugPrint('Reporte escrito en $path');
}

/// Ejecuta [body] sin que los errores de Flutter (overflow, asserts de
/// ListTile, etc.) hagan fallar la prueba. Sirve para los goldens: el estado
/// actual tiene desbordes conocidos (ver baseline_report.md) que no deben
/// impedir fijar la imagen de referencia. Devuelve los errores capturados.
Future<ProbeResult> runIgnoringFlutterErrors(
  Future<void> Function() body,
) async {
  final res = ProbeResult();
  final seen = <String>{};
  final previous = FlutterError.onError;
  FlutterError.onError = (d) => _recordError(d, res, seen);
  try {
    await body();
  } finally {
    FlutterError.onError = previous;
  }
  return res;
}

/// Pantallas adicionales del rol Alumno (pestañas del shell y pantallas de Más).
List<HarnessScreen> _alumnoExtraScreens() => [
      HarnessScreen(
        'Alumno: pestaña Asistencia',
        'alumno',
        () => const AlumnoShell(
            userId: kAlumnoId, nombre: 'María López', initialIndex: 1),
      ),
      HarnessScreen(
        'Alumno: pestaña Justificantes',
        'alumno',
        () => const AlumnoShell(
            userId: kAlumnoId, nombre: 'María López', initialIndex: 2),
      ),
      HarnessScreen(
        'Alumno: pestaña Avisos',
        'alumno',
        () => const AlumnoShell(
            userId: kAlumnoId, nombre: 'María López', initialIndex: 3),
      ),
      HarnessScreen(
        'Alumno: pestaña Más',
        'alumno',
        () => const AlumnoShell(
            userId: kAlumnoId, nombre: 'María López', initialIndex: 4),
      ),
      HarnessScreen(
        'Alumno: Nuevo justificante (CrearJustificanteScreen)',
        'alumno',
        () => const CrearJustificanteScreen(userId: kAlumnoId),
      ),
      HarnessScreen(
        'Alumno: Kárdex (KardexAlumnoScreen)',
        'alumno',
        () => const KardexAlumnoScreen(
            alumnoId: kAlumnoId, nombreAlumno: 'María López'),
      ),
      HarnessScreen(
        'Alumno: Psicología mis citas (CitasAlumnoScreen)',
        'alumno',
        () => const CitasAlumnoScreen(
            alumnoId: kAlumnoId, nombreAlumno: 'María López'),
      ),
      HarnessScreen(
        'Alumno: Noticias (NoticiasFeedScreen)',
        'alumno',
        () => const NoticiasFeedScreen(),
      ),
      HarnessScreen(
        'Alumno: Mis registros (EntradasSalidasScreen)',
        'alumno',
        () => const EntradasSalidasScreen(
            userIdFilter: kAlumnoId, allowExport: false),
      ),
      HarnessScreen(
        'Alumno: Perfil (ProfileScreen)',
        'alumno',
        () => const ProfileScreen(
            userId: kAlumnoId, nombre: 'María Fernanda López Hernández'),
      ),
      HarnessScreen(
        'Alumno: Avisos pantalla completa (NotificacionesScreen)',
        'alumno',
        () => const NotificacionesScreen(userId: kAlumnoId),
      ),
    ];

/// Pantallas adicionales del rol Profesor (pestañas, panel de clase y módulos).
List<HarnessScreen> _profesorExtraScreens() => [
      for (final (i, n) in [
        (1, 'Clases'),
        (2, 'Justificantes'),
        (3, 'Avisos'),
        (4, 'Más')
      ])
        HarnessScreen(
          'Profesor: pestaña $n',
          'profesor',
          () => ProfesorShell(
              userId: kProfesorId, nombre: 'Ana Estrada', initialIndex: i),
        ),
      HarnessScreen(
        'Profesor: Grupos de la materia (GruposScreen)',
        'profesor',
        () => const GruposScreen(
            materiaId: 'mat-1', materiaNombre: kMateriaLarga),
      ),
      for (final (i, n) in [
        (0, 'Asistencia'),
        (1, 'Temas'),
        (2, 'Calificaciones'),
        (3, 'Alumnos'),
        (4, 'Justificantes')
      ])
        HarnessScreen(
          'Profesor: panel de clase, pestaña $n',
          'profesor',
          () => ClasePanelScreen(
            claseId: kClaseId,
            materiaNombre: kMateriaLarga,
            grupo: 'TI-401',
            materiaId: 'mat-1',
            initialTab: i,
          ),
        ),
      HarnessScreen(
        'Profesor: Mis avisos pantalla completa (AvisosProfesorScreen)',
        'profesor',
        () => const AvisosProfesorScreen(
          profesorId: kProfesorId,
          nombreProfesor: 'Ana Estrada',
          materias: [
            {'id': 'mat-1', 'nombre': kMateriaLarga},
          ],
        ),
      ),
      HarnessScreen(
        'Profesor: Crear aviso (CrearAnuncioScreen)',
        'profesor',
        () => const CrearAnuncioScreen(
          profesorId: kProfesorId,
          nombreProfesor: 'Ana Estrada',
          materias: [
            {'id': 'mat-1', 'nombre': kMateriaLarga},
          ],
        ),
      ),
      HarnessScreen(
        'Profesor: Solicitar salón (PedirSalonScreen)',
        'profesor',
        () => const PedirSalonScreen(
          profesorId: kProfesorId,
          nombreProfesor: 'Ana Estrada',
        ),
      ),
      HarnessScreen(
        'Profesor: Detalle de asistencia de un alumno',
        'profesor',
        () => const DetalleAsistenciaAlumnoScreen(
          userId: 'a1',
          alumnoNombre: 'María Fernanda López Hernández',
          materiaId: kClaseId,
          materiaNombre: kMateriaLarga,
          grupo: 'TI-401',
        ),
      ),
      HarnessScreen(
        'Profesor: Predicción de un alumno (PrediccionAlumnoScreen)',
        'profesor',
        () => const PrediccionAlumnoScreen(
          alumnoId: 'a1',
          nombreAlumno: 'María Fernanda López Hernández',
          matricula: '2021000123',
          claseId: kClaseId,
        ),
      ),
    ];

/// Pantallas internas de Alumno/Profesor migradas a AppTopBar (cero overflows).
List<HarnessScreen> _internasAppTopBarScreens() => [
      HarnessScreen(
        'Alumno: Detalle de aviso (AnuncioDetalleScreen)',
        'alumno',
        () => const AnuncioDetalleScreen(
          userId: kAlumnoId,
          anuncio: {
            'id': 'an-1',
            'titulo': 'Suspensión de clases por mantenimiento eléctrico',
            'contenido':
                'Se informa que el viernes no habrá clases en el edificio B.',
            'tipo': 'aviso',
            'materia_nombre': kMateriaLarga,
            'grupo': 'TI-401',
            'leido': true,
            'created_at': '2026-12-01T10:00:00Z',
          },
        ),
      ),
      HarnessScreen(
        'Profesor: Calificaciones de la clase (CalificacionesClaseScreen)',
        'profesor',
        () => const CalificacionesClaseScreen(
          claseId: kClaseId,
          nombreMateria: kMateriaLarga,
          grupo: 'TI-401',
        ),
      ),
      HarnessScreen(
        'Profesor: Temas por fecha (TemasClaseScreen)',
        'profesor',
        () => const TemasClaseScreen(
            claseId: kClaseId, titulo: '$kMateriaLarga · TI-401'),
      ),
      HarnessScreen(
        'Profesor: Alumnos de la materia (AlumnosMateriaScreen)',
        'profesor',
        () => const AlumnosMateriaScreen(
          materiaId: kClaseId,
          materiaNombre: kMateriaLarga,
          grupo: 'TI-401',
        ),
      ),
    ];

/// Pantallas de Psicología: agenda del psicólogo y flujo de agendar del alumno.
List<HarnessScreen> _psicologiaExtraScreens() => [
      HarnessScreen(
        'Psicólogo: Agenda (PsicologoDashboardScreen)',
        'psicologo',
        () => const PsicologoDashboardScreen(
            userId: 'psi-1', nombre: 'Dra. Ana Patricia Ruiz Domínguez'),
      ),
      HarnessScreen(
        'Alumno: Psicología agendar cita (AgendarCitaScreen)',
        'alumno',
        () => AgendarCitaScreen(
          alumnoId: kAlumnoId,
          psicologo: kPsicologoEjemplo,
        ),
      ),
    ];

/// Psicólogo de ejemplo para el flujo de agendar.
final PsicologoDisponible kPsicologoEjemplo = agruparPorPsicologo(
  aplanarDisponibilidad([
    {
      'psicologo_id': 'psi-1',
      'nombre': 'Dra. Ana Patricia Ruiz Domínguez',
      'correo': 'ana.ruiz@uteq.edu.mx',
      'disponibilidad': [
        for (var d = 1; d <= 5; d++)
          {
            'id': 'x-$d',
            'dia_semana': d,
            'hora_inicio': '09:00:00',
            'hora_fin': '13:00:00',
          },
      ],
    },
  ]),
).single;

/// Pantallas adicionales del rol Tutor (pestañas y flujo de solo lectura).
List<HarnessScreen> _tutorExtraScreens() => [
      HarnessScreen(
        'Tutor: Alumnos en riesgo (AlumnosRiesgoScreen)',
        'tutor',
        () => const AlumnosRiesgoScreen(tutorId: kTutorId),
      ),
      for (final (i, n) in [(1, 'Grupos'), (2, 'Justificantes'), (3, 'Más')])
        HarnessScreen(
          'Tutor: pestaña $n',
          'tutor',
          () => TutorShell(
              userId: kTutorId, nombre: 'Roberto Sánchez', initialIndex: i),
        ),
      HarnessScreen(
        'Tutor: Materias del grupo (MateriasScreen)',
        'tutor',
        () => const MateriasScreen(grupo: 'TI-401', soloLectura: true),
      ),
      HarnessScreen(
        'Tutor: Ficha del alumno en solo lectura',
        'tutor',
        () => const FichaAlumnoLecturaScreen(
          alumnoId: 'a1',
          alumnoNombre: 'María Fernanda López Hernández de la Cruz',
          claseId: kClaseId,
          materiaNombre: kMateriaLarga,
          matricula: '2021000123',
        ),
      ),
    ];
