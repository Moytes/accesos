import 'package:acceso/models/justificante.dart';
import 'package:acceso/ui/date_format.dart';
import 'package:flutter_test/flutter_test.dart';

/// JSON real del backend (contrato verificado en producción).
Map<String, dynamic> _json() => {
      'id': 'j-1',
      'alumno_id': 'a-1',
      'user_id': 'u-1',
      'titulo': 'Cita médica',
      'asunto': 'Especialista en traumatología.',
      'imagen_url': 'https://x/1.jpg,https://x/2.jpg',
      'estado_tutor': 'aprobado',
      'tutor_id': 't-1',
      'tutor_comentario': 'Evidencia válida',
      'tutor_nombre': 'Roberto Sánchez',
      'fecha_envio': '2026-11-22T10:00:00Z',
      'fecha_revision': '2026-11-22T12:00:00Z',
      'clases_ids': 'c1,c2',
      'fechas_faltas': '2026-11-25,2026-11-23,2026-11-24',
      'clase_id': 'c1',
      'estado': 'aprobado',
      'users': {
        'nombre': 'María Fernanda López',
        'matricula': '2021000123',
        'grupo': 'TI-401',
        'correo': 'maria@uteq.edu.mx',
      },
      'detalles': [
        {
          'id': 'd1',
          'clase_id': 'c1',
          'materia': 'Móviles',
          'grupo': 'TI-401',
          'fecha_falta': '2026-11-23',
          'estado_profesor': 'pendiente',
          'profesor_id': 'p1',
          'profesor_comentario': null,
          'fecha_revision_profesor': null,
        },
        {
          'id': 'd2',
          'clase_id': 'c1',
          'materia': 'Móviles',
          'grupo': 'TI-401',
          'fecha_falta': '2026-11-24',
          'estado_profesor': 'aplicado',
          'profesor_comentario': 'Ok',
        },
        {
          'id': 'd3',
          'clase_id': 'c9',
          'materia': 'Química',
          'grupo': 'TI-401',
          'fecha_falta': '2026-11-25',
          'estado_profesor': 'rechazado',
        },
      ],
      'clases_del_profesor': [
        {'clase_id': 'c1', 'nombre': 'Móviles', 'grupo': 'TI-401'},
      ],
    };

void main() {
  test('parsea el JSON real del backend', () {
    final j = Justificante.fromJson(_json());
    expect(j.id, 'j-1');
    expect(j.alumnoNombre, 'María Fernanda López');
    expect(j.matricula, '2021000123');
    expect(j.grupo, 'TI-401');
    expect(j.correo, 'maria@uteq.edu.mx');
    expect(j.matriculaGrupo, '2021000123 · TI-401');
    expect(j.iniciales, 'MF');
    expect(j.estadoTutor, 'aprobado');
    expect(j.tutorNombre, 'Roberto Sánchez');
    expect(j.tutorComentario, 'Evidencia válida');
    expect(j.evidencias, ['https://x/1.jpg', 'https://x/2.jpg']);
    expect(j.clasesIds, ['c1', 'c2']);
    expect(j.fechasFaltas, hasLength(3));
    expect(j.fechaEnvio, isNotNull);
    expect(j.fechaRevision, isNotNull);
    expect(j.sesiones, hasLength(3));
    expect(j.sesiones.first.materia, 'Móviles');
    expect(j.sesiones.first.fecha, DateTime(2026, 11, 23));
    expect(j.clasesDelProfesor, ['c1']);
  });

  test('getters: fechas ordenadas, materias, conteos y resumen', () {
    final j = Justificante.fromJson(_json());
    expect(j.fechasOrdenadas, [
      DateTime(2026, 11, 23),
      DateTime(2026, 11, 24),
      DateTime(2026, 11, 25),
    ]);
    expect(j.materiasDistintas, ['Móviles', 'Química']);
    expect(j.pendientes, 1);
    expect(j.aplicadas, 1);
    expect(j.rechazadas, 1);
    expect(j.dictaminadas, 2);
    expect(j.resumenSesiones, '3 sesiones · 2 materias');
    expect(rangoFechas(j.fechasOrdenadas), '23–25 nov 2026');
  });

  test('sesionesDe y sesionesPropias filtran por clases del profesor', () {
    final j = Justificante.fromJson(_json());
    expect(j.sesionesDe(['c1']).map((s) => s.id), ['d1', 'd2']);
    expect(j.sesionesDe(['c9']).map((s) => s.id), ['d3']);
    expect(j.sesionesDe(const []), isEmpty);
    expect(j.sesionesPropias.map((s) => s.id), ['d1', 'd2']);
  });

  test('sin clases_del_profesor se asume ya filtrado por el backend', () {
    final m = _json()..remove('clases_del_profesor');
    expect(Justificante.fromJson(m).sesionesPropias, hasLength(3));
  });

  test('tolera camelCase, listas y nulos', () {
    final j = Justificante.fromJson({
      'id': 7,
      'userId': 'u',
      'estadoTutor': 'Rechazado',
      'tutorComentario': 'No procede',
      'fechaEnvio': '2026-11-22T10:00:00Z',
      'clasesIds': ['a', 'b'],
      'fechasFaltas': ['2026-11-02'],
      'imagenesUrls': ['u1', ' ', 'u2'],
      'alumnoNombre': 'Pedro',
      'detalles': [
        {
          'id': 1,
          'claseId': 'a',
          'materiaNombre': 'Álgebra',
          'fechaFalta': '2026-11-02',
          'estadoProfesor': 'aplicado',
        },
      ],
    });
    expect(j.id, '7');
    expect(j.estadoTutor, 'rechazado');
    expect(j.tutorRechazado, isTrue);
    expect(j.alumnoNombre, 'Pedro');
    expect(j.clasesIds, ['a', 'b']);
    expect(j.evidencias, ['u1', 'u2']);
    expect(j.sesiones.single.materia, 'Álgebra');
    expect(j.sesiones.single.aplicada, isTrue);
    expect(j.correo, isNull);
    expect(j.tutorNombre, isNull);
  });

  test('estadoTutor cae al estado sintético cuando falta', () {
    expect(
        Justificante.fromJson({'estado': 'aplicado'}).estadoTutor, 'aprobado');
    expect(Justificante.fromJson({'estado': 'rechazado'}).estadoTutor,
        'rechazado');
    expect(Justificante.fromJson({}).estadoTutor, 'pendiente');
    expect(Justificante.fromJson({}).nombreMostrar, 'Alumno');
  });

  test('rangoFechas en español', () {
    expect(rangoFechas([DateTime(2026, 11, 23)]), '23 nov 2026');
    expect(rangoFechas([DateTime(2026, 11, 25), DateTime(2026, 11, 23)]),
        '23–25 nov 2026');
    expect(rangoFechas([DateTime(2026, 11, 28), DateTime(2026, 12, 2)]),
        '28 nov – 2 dic 2026');
    expect(rangoFechas([DateTime(2026, 12, 30), DateTime(2027, 1, 2)]),
        '30 dic 2026 – 2 ene 2027');
    expect(rangoFechas(const []), '');
  });
}
