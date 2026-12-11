import 'dart:convert';
import 'dart:io';
import 'package:acceso/models/lista_asistencia_archivo.dart';
import 'package:acceso/models/tema_clase.dart';
import 'package:acceso/navigation/role_router.dart';
import 'package:acceso/screens/admin_screen.dart';
import 'package:acceso/screens/alumnos.dart';
import 'package:acceso/screens/asistencias_materias_screen.dart';
import 'package:acceso/screens/homeprofesor.dart';
import 'package:acceso/screens/psicologia_screens.dart';
import 'package:acceso/screens/sin_acceso_screen.dart';
import 'package:acceso/screens/tutor_screen.dart';
import 'package:acceso/service/api_client.dart';
import 'package:acceso/service/api_result.dart';
import 'package:acceso/service/api_service.dart';
import 'package:acceso/service/connectivity_service.dart';
import 'package:acceso/service/offline_cache_service.dart';
import 'package:acceso/service/offline_sync_queue_service.dart';
import 'package:acceso/service/psicologia_slots.dart';
import 'package:acceso/service/session_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  // ─── DEV-08: disponibilidad y franjas ──────────────────────────────────────
  group('Aplanado de disponibilidad y franjas (DEV-08)', () {
    final raw = <Map<String, dynamic>>[
      {
        'psicologo_id': 'psi-1',
        'nombre': 'Dra. Ana',
        'correo': 'ana@uteq.edu.mx',
        'imagen_url': null,
        'disponibilidad': [
          {
            'id': 'b-2',
            'dia_semana': 3,
            'hora_inicio': '10:00:00',
            'hora_fin': '12:00:00',
          },
          {
            'id': 'b-1',
            'dia_semana': 1,
            'hora_inicio': '09:00:00',
            'hora_fin': '13:00:00',
          },
        ],
      },
      {
        'psicologo_id': 'psi-2',
        'nombre': 'Dr. Beto',
        'disponibilidad': [],
      },
    ];

    test('aplana a bloques por psicólogo con el id del bloque y ordena', () {
      final bloques = aplanarDisponibilidad(raw);
      expect(bloques.length, 2);
      expect(bloques[0].id, 'b-1'); // lunes antes que miércoles
      expect(bloques[0].psicologoId, 'psi-1');
      expect(bloques[0].psicologoNombre, 'Dra. Ana');
      expect(bloques[0].horaInicio, '09:00');
      expect(bloques[0].horaFin, '13:00');
      expect(bloques[1].diaSemana, 3);
    });

    test('ignora bloques inválidos (hora fin <= inicio, día fuera de 1..7)', () {
      final bloques = aplanarDisponibilidad([
        {
          'psicologo_id': 'p',
          'nombre': 'X',
          'disponibilidad': [
            {'id': '1', 'dia_semana': 9, 'hora_inicio': '09:00', 'hora_fin': '10:00'},
            {'id': '2', 'dia_semana': 1, 'hora_inicio': '10:00', 'hora_fin': '09:00'},
            {'id': '3', 'dia_semana': 2, 'hora_inicio': 'xx', 'hora_fin': '09:00'},
          ],
        },
      ]);
      expect(bloques, isEmpty);
    });

    test('solo coincide con fechas del día de la semana del bloque (lunes=1)', () {
      final lunes = aplanarDisponibilidad(raw).first;
      expect(lunes.coincideConFecha(DateTime(2026, 12, 14)), isTrue); // lunes
      expect(lunes.coincideConFecha(DateTime(2026, 12, 15)), isFalse); // martes
      final prox = proximaFechaValida(lunes, DateTime(2026, 12, 10)); // jueves
      expect(prox, DateTime(2026, 12, 14));
    });

    test('genera franjas de 50 min dentro del bloque', () {
      final lunes = aplanarDisponibilidad(raw).first; // 09:00-13:00
      final franjas = franjasDisponibles(
        bloque: lunes,
        fecha: DateTime(2026, 12, 14),
        ahora: DateTime(2026, 12, 10, 8),
      );
      expect(
        franjas.map((f) => '${f.inicio}-${f.fin}').toList(),
        ['09:00-09:50', '09:50-10:40', '10:40-11:30', '11:30-12:20'],
      );
      // 12:20-13:10 excede el bloque: no se ofrece.
    });

    test('excluye franjas solapadas con citas existentes y canceladas no cuentan',
        () {
      final lunes = aplanarDisponibilidad(raw).first;
      final franjas = franjasDisponibles(
        bloque: lunes,
        fecha: DateTime(2026, 12, 14),
        ahora: DateTime(2026, 12, 10, 8),
        citasExistentes: [
          {
            'fecha': '2026-12-14',
            'hora_inicio': '09:50:00',
            'hora_fin': '10:40:00',
            'estado': 'agendada',
          },
          {
            'fecha': '2026-12-14T00:00:00',
            'hora_inicio': '11:30',
            'hora_fin': '12:20',
            'estado': 'cancelada', // no bloquea
          },
          {
            'fecha': '2026-12-21', // otro día: no bloquea
            'hora_inicio': '09:00',
            'hora_fin': '09:50',
            'estado': 'agendada',
          },
        ],
      );
      expect(
        franjas.map((f) => f.inicio).toList(),
        ['09:00', '10:40', '11:30'],
      );
    });

    test('hoy solo ofrece franjas futuras; fechas pasadas o de otro día no', () {
      final lunes = aplanarDisponibilidad(raw).first;
      final hoyLunes = DateTime(2026, 12, 14);
      final franjas = franjasDisponibles(
        bloque: lunes,
        fecha: hoyLunes,
        ahora: DateTime(2026, 12, 14, 10, 0),
      );
      expect(franjas.map((f) => f.inicio).toList(), ['10:40', '11:30']);

      expect(
        franjasDisponibles(
          bloque: lunes,
          fecha: DateTime(2026, 12, 7), // lunes pasado
          ahora: DateTime(2026, 12, 10),
        ),
        isEmpty,
      );
      expect(
        franjasDisponibles(
          bloque: lunes,
          fecha: DateTime(2026, 12, 15), // martes
          ahora: DateTime(2026, 12, 10),
        ),
        isEmpty,
      );
    });
  });

  // ─── Agenda de psicología: ocupados, días, agrupación ──────────────────────
  group('Psicología: franjas con ocupados, días y agenda', () {
    final raw = <Map<String, dynamic>>[
      {
        'psicologo_id': 'psi-1',
        'nombre': 'Dra. Ana Patricia Ruiz',
        'correo': 'ana@uteq.edu.mx',
        'disponibilidad': [
          {'id': 'b-2', 'dia_semana': 3, 'hora_inicio': '15:00:00', 'hora_fin': '18:00:00'},
          {'id': 'b-1', 'dia_semana': 1, 'hora_inicio': '09:00:00', 'hora_fin': '13:00:00'},
        ],
      },
      {
        'psicologo_id': 'psi-2',
        'nombre': 'Dr. Beto',
        'disponibilidad': [
          {'id': 'b-3', 'dia_semana': 2, 'hora_inicio': '10:00:00', 'hora_fin': '12:00:00'},
        ],
      },
    ];
    final ahora = DateTime(2026, 12, 10, 8); // jueves
    final lunes14 = DateTime(2026, 12, 14);

    test('parseHorariosOcupados ignora filas inválidas y acepta HH:mm:ss', () {
      final o = parseHorariosOcupados([
        {'fecha': '2026-12-14', 'hora_inicio': '09:50:00', 'hora_fin': '10:40:00'},
        {'fecha': '2026-12-14T00:00:00', 'hora_inicio': '11:00', 'hora_fin': '11:50'},
        {'fecha': '2026-12-14', 'hora_inicio': 'x', 'hora_fin': '11:50'},
        {'hora_inicio': '09:00', 'hora_fin': '09:50'},
      ]);
      expect(o, [
        const HorarioOcupado('2026-12-14', 590, 640),
        const HorarioOcupado('2026-12-14', 660, 710),
      ]);
    });

    test('franjasDisponibles descuenta las ocupadas por OTROS alumnos', () {
      final lunes = aplanarDisponibilidad(raw).firstWhere((b) => b.id == 'b-1');
      final libres = franjasDisponibles(
        bloque: lunes,
        fecha: lunes14,
        ahora: ahora,
        ocupados: const [HorarioOcupado('2026-12-14', 540, 590)],
        citasExistentes: [
          {'fecha': '2026-12-14', 'hora_inicio': '10:40', 'hora_fin': '11:30', 'estado': 'agendada'},
        ],
      );
      expect(libres.map((f) => f.inicio).toList(), ['09:50', '11:30']);
    });

    test('ocupados parciales (solape) bloquean la franja; otro día no', () {
      final lunes = aplanarDisponibilidad(raw).firstWhere((b) => b.id == 'b-1');
      final f = franjasDelBloque(
        bloque: lunes,
        fecha: lunes14,
        ahora: ahora,
        ocupados: const [
          HorarioOcupado('2026-12-14', 600, 620), // 10:00-10:20 solapa 09:50-10:40
          HorarioOcupado('2026-12-21', 540, 590), // otro lunes
        ],
      );
      expect(f.map((e) => '${e.franja.inicio}:${e.ocupada}').toList(), [
        '09:00:false',
        '09:50:true',
        '10:40:false',
        '11:30:false',
      ]);
    });

    test('ocupadosDeCitas ignora canceladas y filtra por psicólogo', () {
      final o = ocupadosDeCitas([
        {'psicologo_id': 'psi-1', 'fecha': '2026-12-14', 'hora_inicio': '09:00', 'hora_fin': '09:50', 'estado': 'agendada'},
        {'psicologo_id': 'psi-1', 'fecha': '2026-12-14', 'hora_inicio': '10:00', 'hora_fin': '10:50', 'estado': 'cancelada'},
        {'psicologo_id': 'psi-2', 'fecha': '2026-12-14', 'hora_inicio': '11:00', 'hora_fin': '11:50', 'estado': 'agendada'},
      ], psicologoId: 'psi-1');
      expect(o.single.inicioMin, 540);
    });

    test('franjasDelDia junta bloques, ordena y no ofrece pasadas de hoy', () {
      final bloques = aplanarDisponibilidad(raw)
          .where((b) => b.psicologoId == 'psi-1')
          .toList();
      final miercoles = DateTime(2026, 12, 16);
      final f = franjasDelDia(bloques: bloques, fecha: miercoles, ahora: ahora);
      expect(f.map((e) => e.franja.inicio).toList(), ['15:00', '15:50', '16:40']);
      // Miércoles 16, 15:30: la franja de las 15:00 ya pasó.
      final hoy = franjasDelDia(
          bloques: bloques, fecha: miercoles, ahora: DateTime(2026, 12, 16, 15, 30));
      expect(hoy.map((e) => e.franja.inicio).toList(), ['15:50', '16:40']);
    });

    test('diasDisponibles lista solo días de atención con franjas libres', () {
      final bloques = aplanarDisponibilidad(raw)
          .where((b) => b.psicologoId == 'psi-1')
          .toList();
      final dias = diasDisponibles(
        bloques: bloques,
        ahora: ahora,
        horizonteDias: 14,
        ocupados: const [
          HorarioOcupado('2026-12-14', 540, 590),
          // Miércoles 16 completamente ocupado.
          HorarioOcupado('2026-12-16', 900, 1080),
        ],
      );
      expect(dias.map((d) => d.fecha.day).toList(), [14, 16, 21, 23]);
      expect(dias[0].libres, 3); // 4 franjas, 1 ocupada
      expect(dias[0].total, 4);
      expect(dias[1].completo, isTrue);
      expect(dias[2].libres, 4);
      expect(dias.every((d) => d.fecha.weekday == 1 || d.fecha.weekday == 3), isTrue);
    });

    test('agruparPorPsicologo: uno por psicólogo con resumen ordenado', () {
      final g = agruparPorPsicologo(aplanarDisponibilidad(raw));
      expect(g.length, 2);
      final ana = g.firstWhere((p) => p.id == 'psi-1');
      expect(ana.resumenHorarios, 'Lunes 09:00–13:00 · Miércoles 15:00–18:00');
      expect(ana.diasQueAtiende, ['Lunes', 'Miércoles']);
      expect(ana.correo, 'ana@uteq.edu.mx');
    });

    test('inicialesDe ignora títulos', () {
      expect(inicialesDe('Dra. Ana Patricia Ruiz'), 'AP');
      expect(inicialesDe('Dr. Beto'), 'B');
      expect(inicialesDe('  '), '?');
    });

    test('CitaPsicologica: parseo, horario y próxima', () {
      final c = CitaPsicologica.fromJson({
        'id': 'c1',
        'psicologo_id': 'psi-1',
        'psicologo_nombre': 'Dra. Ana',
        'psicologo_correo': 'ana@uteq.edu.mx',
        'fecha': '2026-12-17T00:00:00',
        'hora_inicio': '10:00:00',
        'hora_fin': '10:50:00',
        'estado': 'agendada',
        'alumno_nombre': 'María',
        'alumno_matricula': '123',
        'es_seguimiento': true,
      });
      expect(c.horario, '10:00 – 10:50');
      expect(c.duracionMin, 50);
      expect(c.fecha, DateTime(2026, 12, 17));
      expect(c.esSeguimiento, isTrue);
      expect(c.esProxima(DateTime(2026, 12, 17, 10, 30)), isTrue);
      expect(c.esProxima(DateTime(2026, 12, 17, 11)), isFalse);
    });

    List<CitaPsicologica> citas() => [
          for (final j in [
            {'id': 'a', 'fecha': '2026-12-12', 'hora_inicio': '10:00', 'hora_fin': '10:50', 'estado': 'agendada'},
            {'id': 'b', 'fecha': '2026-12-11', 'hora_inicio': '09:00', 'hora_fin': '09:50', 'estado': 'agendada'},
            {'id': 'c', 'fecha': '2026-12-11', 'hora_inicio': '12:00', 'hora_fin': '12:50', 'estado': 'agendada'},
            {'id': 'd', 'fecha': '2026-11-02', 'hora_inicio': '09:00', 'hora_fin': '09:50', 'estado': 'completada'},
            {'id': 'e', 'fecha': '2026-12-15', 'hora_inicio': '09:00', 'hora_fin': '09:50', 'estado': 'cancelada'},
            {'id': 'f', 'fecha': '2026-12-10', 'hora_inicio': '07:00', 'hora_fin': '07:50', 'estado': 'agendada'},
          ])
            CitaPsicologica.fromJson(j),
        ];

    test('agruparCitasAlumno: próxima, próximas e historial', () {
      final g = agruparCitasAlumno(citas(), ahora: DateTime(2026, 12, 10, 8, 30));
      // 'f' (07:00) ya terminó: historial. La próxima es 'b'.
      expect(g.proxima!.id, 'b');
      expect(g.proximas.map((c) => c.id).toList(), ['c', 'a']);
      expect(g.historial.map((c) => c.id).toList(), ['e', 'f', 'd']);
    });

    test('filtrarAgenda: próximas = agendadas de hoy en adelante', () {
      final now = DateTime(2026, 12, 10, 20); // fin del día
      expect(
        filtrarAgenda(citas(), FiltroAgenda.proximas, ahora: now).map((c) => c.id).toSet(),
        {'a', 'b', 'c', 'f'},
      );
      expect(
        filtrarAgenda(citas(), FiltroAgenda.historial, ahora: now).map((c) => c.id).toSet(),
        {'d', 'e'},
      );
      expect(filtrarAgenda(citas(), FiltroAgenda.todas, ahora: now).length, 6);
    });

    test('agruparCitasPorDia ordena por hora; KPIs hoy y semana', () {
      final porDia = agruparCitasPorDia(citas());
      expect(porDia[DateTime(2026, 12, 11)]!.map((c) => c.id).toList(), ['b', 'c']);
      final hoy = DateTime(2026, 12, 10);
      expect(citasActivasEnDia(citas(), hoy), 1);
      // Semana lun 7 - dom 13: f (10), b y c (11), a (12); la cancelada del 15 no.
      expect(citasActivasEnSemana(citas(), hoy), 4);
      expect(inicioDeSemana(hoy), DateTime(2026, 12, 7));
    });
  });

  // ─── DEV-09: ApiResult ─────────────────────────────────────────────────────
  group('ApiResult (DEV-09)', () {
    test('403 => mensaje fijo de permiso', () {
      final r = ApiResult<void>.fromResponse(
        http.Response(jsonEncode({'message': 'Solo profesores'}), 403),
      );
      expect(r.isForbidden, isTrue);
      expect(r.isSuccess, isFalse);
      expect(r.userMessage, 'No tienes permiso para esta acción.');
    });

    test('409 y 422 => mensaje del backend', () {
      final c = ApiResult<void>.fromResponse(
        http.Response(jsonEncode({'message': 'La justificación ya fue revisada'}), 409),
      );
      expect(c.isConflict, isTrue);
      expect(c.userMessage, 'La justificación ya fue revisada');

      final u = ApiResult<void>.fromResponse(
        http.Response(jsonEncode({'message': 'Cita en el pasado'}), 422),
      );
      expect(u.isUnprocessable, isTrue);
      expect(u.userMessage, 'Cita en el pasado');
      expect(mensajeAgendarCita(u), 'Cita en el pasado');
    });

    test('mensajes de agendar 409/422 sin cuerpo usan texto claro por defecto', () {
      final c = ApiResult<void>.failure(statusCode: 409);
      expect(mensajeAgendarCita(c), contains('traslapa'));
      final u = ApiResult<void>.failure(statusCode: 422);
      expect(mensajeAgendarCita(u), contains('No se puede agendar'));
    });

    test('encolado no es éxito; sin red es networkError', () {
      final q = ApiResult<void>.queued();
      expect(q.isPending, isTrue);
      expect(q.isSuccess, isFalse);
      expect(q.isFailure, isFalse);
      final n = ApiResult<void>.failure(networkError: true);
      expect(n.userMessage, contains('Sin conexión'));
    });

    test('datos de caché marcan fromCache y siguen siendo éxito', () {
      final r = ApiResult<List<int>>.success([1], fromCache: true);
      expect(r.isSuccess, isTrue);
      expect(r.fromCache, isTrue);
      expect(r.dataOr(const []), [1]);
    });

    group('con ApiService y servidor simulado', () {
      late Directory tempDir;

      setUp(() async {
        tempDir = await Directory.systemTemp.createTemp('cp_f2_api_');
        OfflineCacheService().configureForTest(rootDir: tempDir);
        OfflineSyncQueueService().configureForTest(rootDir: tempDir);
        await OfflineSyncQueueService().setActiveUser('tutor_1');
        ConnectivityService().isOnline.value = true;
      });

      tearDown(() async {
        ApiClient().configureForTest(httpClient: null);
        ConnectivityService().isOnline.value = true;
        OfflineCacheService().configureForTest(rootDir: null);
        OfflineSyncQueueService().configureForTest(rootDir: null);
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      for (final entry in {
        403: {'message': 'x'},
        409: {'message': 'Ya revisado'},
        422: {'message': 'Dato inválido'},
      }.entries) {
        test('revisarJustificanteResult propaga ${entry.key} sin estado compartido',
            () async {
          ApiClient().configureForTest(
            token: 't',
            httpClient: MockClient(
              (_) async => http.Response(jsonEncode(entry.value), entry.key),
            ),
          );
          final r = await ApiService().revisarJustificanteResult(
            justificanteId: 'j1',
            tutorId: 'tutor_1',
            nuevoEstado: 'aprobado',
          );
          expect(r.statusCode, entry.key);
          expect(r.isSuccess, isFalse);
          expect(r.isPending, isFalse);
          if (entry.key == 403) {
            expect(r.userMessage, 'No tienes permiso para esta acción.');
          } else {
            expect(r.userMessage, entry.value['message']);
          }
        });
      }

      test('revisarJustificanteResult sin red queda "pendiente de envío", no éxito',
          () async {
        ApiClient().configureForTest(
          token: 't',
          httpClient: MockClient((_) async {
            throw const SocketException('sin red');
          }),
        );
        final r = await ApiService().revisarJustificanteResult(
          justificanteId: 'j9',
          tutorId: 'tutor_1',
          nuevoEstado: 'rechazado',
          comentario: 'x',
        );
        expect(r.isPending, isTrue);
        expect(r.isSuccess, isFalse);
        final pend = await OfflineSyncQueueService().getPendingItems();
        expect(pend.length, 1);
        expect(pend.first.path, '/justificantes/j9/revisar');
      });

      test('lectura 200 devuelve datos; sin red sin caché devuelve error de red',
          () async {
        ApiClient().configureForTest(
          token: 't',
          httpClient: MockClient((req) async {
            if (req.url.path.endsWith('/psicologia/disponibilidad')) {
              return http.Response(
                jsonEncode([
                  {
                    'psicologo_id': 'p1',
                    'nombre': 'Ana',
                    'disponibilidad': [
                      {
                        'id': 'b1',
                        'dia_semana': 1,
                        'hora_inicio': '09:00:00',
                        'hora_fin': '10:00:00',
                      }
                    ],
                  }
                ]),
                200,
              );
            }
            throw const SocketException('sin red');
          }),
        );
        final ok = await ApiService().getDisponibilidadPsicologosResult();
        expect(ok.isSuccess, isTrue);
        expect(ok.fromCache, isFalse);
        expect(aplanarDisponibilidad(ok.data!).single.id, 'b1');

        // Sin red: la disponibilidad ya está cacheada => fromCache true.
        ApiClient().configureForTest(
          token: 't',
          httpClient: MockClient((_) async {
            throw const SocketException('sin red');
          }),
        );
        final cached = await ApiService().getDisponibilidadPsicologosResult();
        expect(cached.isSuccess, isTrue);
        expect(cached.fromCache, isTrue);

        // Las citas son sensibles: nunca se cachean => error de red.
        final citas = await ApiService().getCitasAlumnoResult('al1');
        expect(citas.isSuccess, isFalse);
        expect(citas.networkError, isTrue);
      });

      test('horarios ocupados: consulta con rango, 404 falla y no se cachea',
          () async {
        late Uri visto;
        ApiClient().configureForTest(
          token: 't',
          httpClient: MockClient((req) async {
            visto = req.url;
            return http.Response(
              jsonEncode([
                {
                  'fecha': '2026-12-11',
                  'hora_inicio': '09:00:00',
                  'hora_fin': '09:50:00'
                }
              ]),
              200,
            );
          }),
        );
        final ok = await ApiService().getHorariosOcupadosPsicologoResult(
            'psi-1', '2026-12-10', '2027-03-10');
        expect(visto.path, endsWith('/psicologia/psicologos/psi-1/ocupados'));
        expect(visto.queryParameters,
            {'desde': '2026-12-10', 'hasta': '2027-03-10'});
        expect(parseHorariosOcupados(ok.data!).single.fecha, '2026-12-11');

        ApiClient().configureForTest(
          token: 't',
          httpClient: MockClient(
              (_) async => http.Response('{"message":"no existe"}', 404)),
        );
        final falla = await ApiService().getHorariosOcupadosPsicologoResult(
            'psi-1', '2026-12-10', '2027-03-10');
        expect(falla.isSuccess, isFalse);
        expect(falla.isNotFound, isTrue);

        // Clave sensible (psi_citas*): sin red tampoco hay caché.
        ApiClient().configureForTest(
          token: 't',
          httpClient: MockClient((_) async {
            throw const SocketException('sin red');
          }),
        );
        final sinRed = await ApiService().getHorariosOcupadosPsicologoResult(
            'psi-1', '2026-12-10', '2027-03-10');
        expect(sinRed.isSuccess, isFalse);
        expect(sinRed.networkError, isTrue);
      });

      test('login 403 sin roles conserva el mensaje del backend', () async {
        ApiClient().configureForTest(
          token: null,
          httpClient: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'success': false,
                'error': 'forbidden',
                'message':
                    'Tu cuenta no tiene un rol asignado. Contacta a la administración.',
              }),
              403,
            ),
          ),
        );
        final r = await ApiService().loginResult('a@b.c', 'x');
        expect(r.data, isNull);
        expect(r.statusCode, 403);
        expect(
          r.message,
          'Tu cuenta no tiene un rol asignado. Contacta a la administración.',
        );
      });
    });
  });

  // ─── DEV-10: cola offline ──────────────────────────────────────────────────
  group('Cola offline (DEV-10)', () {
    late Directory tempDir;
    final queue = OfflineSyncQueueService();

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('cp_f2_queue_');
      queue.configureForTest(rootDir: tempDir);
      await queue.setActiveUser('alumno_9');
    });

    tearDown(() async {
      queue.configureForTest(rootDir: null);
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    test('un 401 NO borra la cola y se conserva en disco por userId', () async {
      await queue.enqueue(
        method: 'PATCH',
        path: '/justificantes/j1/revisar',
        body: {'nuevoEstado': 'aprobado'},
        description: 'Revisión',
      );
      queue.registerHandlers(
        sender: (m, p, b) async => http.Response('{}', 401),
      );
      final res = await queue.processQueue();
      expect(res.processed, 0);
      expect(res.remaining, 1);

      // Simula reinicio: memoria limpia, mismo directorio.
      queue.configureForTest(rootDir: tempDir);
      await queue.setActiveUser('otro_usuario');
      expect((await queue.getPendingItems()).length, 0);
      await queue.setActiveUser('alumno_9');
      final items = await queue.getPendingItems();
      expect(items.length, 1);
      expect(items.first.retryCount, 1);
    });

    test('endSession(preserveQueue: true) conserva la cola; el cierre voluntario la purga',
        () async {
      SharedPreferences.setMockInitialValues({});
      await SessionService().startSession(
        userId: 'alumno_9',
        nombre: 'A',
        rol: 'alumno',
      );
      await queue.enqueue(
        method: 'POST',
        path: '/x',
        body: const {},
        description: 'pendiente',
      );
      await SessionService().endSession(preserveQueue: true);
      queue.configureForTest(rootDir: tempDir);
      await queue.setActiveUser('alumno_9');
      expect((await queue.getPendingItems()).length, 1);

      await SessionService().startSession(
        userId: 'alumno_9',
        nombre: 'A',
        rol: 'alumno',
      );
      await SessionService().endSession();
      queue.configureForTest(rootDir: tempDir);
      await queue.setActiveUser('alumno_9');
      expect((await queue.getPendingItems()).length, 0);
      SessionService().dispose();
    });

    test('un rechazo 403/409/422 saca el ítem y deja aviso visible hasta descartarlo',
        () async {
      await queue.enqueue(
        method: 'PATCH',
        path: '/a',
        body: const {},
        description: 'Asistencia (2026-12-01: falta)',
      );
      await queue.enqueue(
        method: 'PATCH',
        path: '/b',
        body: const {},
        description: 'Revisión',
      );
      queue.registerHandlers(
        sender: (m, p, b) async => p == '/a'
            ? http.Response(jsonEncode({'message': 'No eres el profesor'}), 403)
            : http.Response(jsonEncode({'message': 'Ya revisado'}), 409),
      );
      final res = await queue.processQueue();
      expect(res.failedPermanent, 2);
      expect(res.remaining, 0);
      expect(queue.lastSyncError.value, isNotNull);
      expect(queue.lastSyncError.value, contains('sin permiso'));
      expect(queue.lastSyncError.value, contains('Ya revisado'));
      queue.dismissSyncError();
      expect(queue.lastSyncError.value, isNull);
    });

    test('claves psi_citas* no se persisten en caché', () async {
      final cache = OfflineCacheService();
      cache.configureForTest(rootDir: tempDir);
      await cache.saveJson('psi_citas_alumno_1', [
        {'motivo': 'confidencial'}
      ], userId: 'u1');
      await cache.saveJson('psi_citas_agenda_1', [], userId: 'u1');
      await cache.saveJson('psi_disponibilidad', [], userId: 'u1');
      expect(await cache.readJson<dynamic>('psi_citas_alumno_1', userId: 'u1'),
          isNull);
      expect(await cache.readJson<dynamic>('psi_citas_agenda_1', userId: 'u1'),
          isNull);
      expect(await cache.readJson<dynamic>('psi_disponibilidad', userId: 'u1'),
          isNotNull);
      cache.configureForTest(rootDir: null);
    });
  });

  // ─── DEV-11: enrutamiento ──────────────────────────────────────────────────
  group('RoleRouter (DEV-11)', () {
    test('tutor => TutorScreen (no el dashboard de profesor)', () {
      final w = RoleRouter.buildHomeForRole(rol: 'tutor', userId: 'u');
      expect(w, isA<TutorScreen>());
      expect(w, isNot(isA<ProfessorDashboard>()));
      expect(
        RoleRouter.buildHomeForRole(rol: ' Tutor ', userId: 'u'),
        isA<TutorScreen>(),
      );
    });

    test('roles conocidos conservan su pantalla', () {
      expect(RoleRouter.buildHomeForRole(rol: 'alumno', userId: 'u'),
          isA<AsistenciasScreen>());
      expect(RoleRouter.buildHomeForRole(rol: 'profesor', userId: 'u'),
          isA<ProfessorDashboard>());
      expect(RoleRouter.buildHomeForRole(rol: 'admin', userId: 'u'),
          isA<AdminScreen>());
      expect(RoleRouter.buildHomeForRole(rol: 'psicologo', userId: 'u'),
          isA<PsicologoDashboardScreen>());
    });

    test('rol vacío o desconocido => Sin acceso (no se asume alumno)', () {
      expect(RoleRouter.buildHomeForRole(rol: '', userId: 'u'),
          isA<SinAccesoScreen>());
      expect(RoleRouter.buildHomeForRole(rol: '   ', userId: 'u'),
          isA<SinAccesoScreen>());
      expect(RoleRouter.buildHomeForRole(rol: 'conserje', userId: 'u'),
          isA<SinAccesoScreen>());
    });

    testWidgets('Sin acceso muestra mensaje y botón de cerrar sesión',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: SinAccesoScreen(userId: 'u', rol: '')),
      );
      expect(find.text('Sin acceso'), findsOneWidget);
      expect(find.text('Cerrar sesión'), findsOneWidget);
      expect(find.textContaining('no tiene un rol asignado'), findsOneWidget);
    });

    test('switchActiveRole solo acepta roles que el usuario tiene', () async {
      await SessionService().startSession(
        userId: 'u1',
        nombre: 'N',
        rol: 'profesor',
        roles: ['profesor', 'tutor'],
      );
      expect(await SessionService().switchActiveRole('admin'), isFalse);
      expect(SessionService().rol, 'profesor');
      expect(await SessionService().switchActiveRole('Tutor'), isTrue);
      expect(SessionService().rol, 'tutor'); // rol canónico del usuario
      expect(await SessionService().switchActiveRole(''), isFalse);
      await SessionService().endSession();
      SessionService().dispose();
    });
  });

  // ─── DEV-14 / DEV-15 ───────────────────────────────────────────────────────
  group('Lista oficial y temas (DEV-14 / DEV-15)', () {
    setUp(() {
      OfflineCacheService().configureForTest(memoryOnly: true);
      OfflineSyncQueueService().configureForTest(rootDir: null);
    });

    tearDown(() {
      ApiClient().configureForTest(httpClient: null);
      OfflineCacheService().configureForTest(rootDir: null, memoryOnly: false);
    });

    test('descarga xlsx con query del contrato y nombre de Content-Disposition',
        () async {
      Uri? visto;
      ApiClient().configureForTest(
        token: 't',
        httpClient: MockClient((req) async {
          visto = req.url;
          return http.Response.bytes(
            [80, 75, 3, 4],
            200,
            headers: {
              'content-type':
                  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
              'content-disposition':
                  'attachment; filename="lista_asistencia_TI-401_Moviles_U2.xlsx"',
            },
          );
        }),
      );
      final r = await ApiService().descargarListaAsistencia(
        claseId: 'c-1',
        unidad: 2,
        desde: '2026-09-01',
        hasta: '2026-10-15',
      );
      expect(r.isSuccess, isTrue);
      expect(r.data!.bytes.length, 4);
      expect(r.data!.fileName, 'lista_asistencia_TI-401_Moviles_U2.xlsx');
      expect(visto!.path, endsWith('/reportes/lista-asistencia'));
      expect(visto!.queryParameters, {
        'claseId': 'c-1',
        'unidad': '2',
        'desde': '2026-09-01',
        'hasta': '2026-10-15',
      });
    });

    test('Todas las unidades no envía el parámetro unidad; 403 mensaje de permiso',
        () async {
      Uri? visto;
      ApiClient().configureForTest(
        token: 't',
        httpClient: MockClient((req) async {
          visto = req.url;
          return http.Response(jsonEncode({'message': 'no'}), 403);
        }),
      );
      final r = await ApiService().descargarListaAsistencia(claseId: 'c-1');
      expect(visto!.queryParameters.containsKey('unidad'), isFalse);
      expect(r.isForbidden, isTrue);
      expect(r.userMessage, 'No tienes permiso para esta acción.');
    });

    test('nombre de archivo seguro y extensión .xlsx', () {
      expect(
        ListaAsistenciaArchivo.nombreDesdeContentDisposition(
          'attachment; filename="../../etc/x.xlsx"',
          fallback: 'f.xlsx',
        ),
        'x.xlsx',
      );
      expect(
        ListaAsistenciaArchivo.nombreDesdeContentDisposition(
          null,
          fallback: 'lista_todas',
        ),
        'lista_todas.xlsx',
      );
    });

    test('temas: PUT/DELETE con la ruta del contrato y unidades distintas', () async {
      final calls = <String>[];
      ApiClient().configureForTest(
        token: 't',
        httpClient: MockClient((req) async {
          calls.add('${req.method} ${req.url.path}');
          if (req.method == 'GET') {
            return http.Response(
              jsonEncode([
                {'id': 'a', 'fecha': '2026-09-01', 'unidad': 1, 'tema': 'Intro'},
                {'id': 'b', 'fecha': '2026-09-08', 'unidad': 2, 'tema': 'Estado'},
                {'id': 'c', 'fecha': '2026-09-15', 'unidad': 2, 'tema': 'Red'},
              ]),
              200,
            );
          }
          if (req.method == 'PUT') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            expect(body['fecha'], '2026-09-22');
            expect(body['unidad'], 3);
            expect(body['tema'], 'Persistencia');
            return http.Response(
              jsonEncode({
                'id': 'd',
                'fecha': '2026-09-22',
                'unidad': 3,
                'tema': 'Persistencia',
              }),
              200,
            );
          }
          return http.Response('', 204);
        }),
      );
      final api = ApiService();
      final lista = await api.getTemasClase('c-1');
      expect(TemaClase.unidadesDe(lista.data!), [1, 2]);

      final put = await api.guardarTemaClase(
        claseId: 'c-1',
        fecha: '2026-09-22',
        unidad: 3,
        tema: ' Persistencia ',
      );
      expect(put.isSuccess, isTrue);
      expect(put.data!.unidad, 3);

      final del = await api.eliminarTemaClase(claseId: 'c-1', fecha: '2026-09-22');
      expect(del.isSuccess, isTrue);
      expect(calls, [
        'GET /api/academico/clases/c-1/temas',
        'PUT /api/academico/clases/c-1/temas',
        'DELETE /api/academico/clases/c-1/temas/2026-09-22',
      ]);
    });

    test('PATCH de asistencia envía reservacionId cuando existe', () async {
      Map<String, dynamic>? body;
      ApiClient().configureForTest(
        token: 't',
        httpClient: MockClient((req) async {
          body = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response('{}', 200);
        }),
      );
      final r = await ApiService().updateAsistenciaResult(
        'c-1',
        'u-1',
        '2026-09-01',
        'falta',
        reservacionId: 'res-7',
      );
      expect(r.isSuccess, isTrue);
      expect(body!['reservacionId'], 'res-7');

      await ApiService()
          .updateAsistenciaResult('c-1', 'u-1', '2026-09-01', 'falta');
      expect(body!.containsKey('reservacionId'), isFalse);
    });
  });

  // ─── Tutor: asistencia solo lectura ────────────────────────────────────────
  group('AsistenciasMateriasScreen solo lectura (DEV-11)', () {
    setUp(() {
      OfflineCacheService().configureForTest(memoryOnly: true);
      OfflineSyncQueueService().configureForTest(rootDir: null);
      ApiClient().configureForTest(
        token: 't',
        httpClient: MockClient((req) async {
          if (req.url.path.endsWith('/asistencias-tabla')) {
            return http.Response(
              jsonEncode({
                'alumnos': [
                  {'id': 'a1', 'nombre': 'Luis Pérez', 'matricula': '1'}
                ],
                'fechas': ['2026-09-01'],
                'asistencias': {
                  'a1': {'2026-09-01': 'presente'}
                },
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/temas')) {
            return http.Response('[]', 200);
          }
          return http.Response('[]', 200);
        }),
      );
    });

    tearDown(() {
      ApiClient().configureForTest(httpClient: null);
      OfflineCacheService().configureForTest(rootDir: null, memoryOnly: false);
    });

    testWidgets('tutor: sin QR ni edición; profesor: con QR y edición',
        (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          home: AsistenciasMateriasScreen(
            claseId: 'c1',
            nombreMateria: 'Móviles',
            grupo: 'TI-401',
            soloLectura: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Luis Pérez'), findsOneWidget);
      expect(find.byTooltip('Pase QR'), findsNothing);
      expect(find.textContaining('Solo consulta'), findsOneWidget);
      // Tocar la celda no abre el diálogo de edición.
      await tester.tap(find.text('P').last);
      await tester.pumpAndSettle();
      expect(find.text('Guardar'), findsNothing);

      // Fase 5: la edición con diálogo vive en la tabla (ancho >= 840); en
      // pantallas angostas se edita con P/R/F por fecha.
      tester.view.physicalSize = const Size(1024, 768);
      await tester.pumpWidget(
        const MaterialApp(
          home: AsistenciasMateriasScreen(
            claseId: 'c1',
            nombreMateria: 'Móviles',
            grupo: 'TI-401',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Pase QR'), findsOneWidget);
      await tester.tap(find.text('P').last);
      await tester.pumpAndSettle();
      expect(find.text('Guardar'), findsOneWidget);
      // 'justificado' no es una opción de captura manual (422 en backend).
      expect(find.text('Justificado (J)'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('403 en la tabla muestra error con reintento, no una lista vacía',
        (tester) async {
      ApiClient().configureForTest(
        token: 't',
        httpClient: MockClient(
          (_) async => http.Response(jsonEncode({'message': 'x'}), 403),
        ),
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: AsistenciasMateriasScreen(
            claseId: 'c1',
            nombreMateria: 'Móviles',
            grupo: 'TI-401',
            soloLectura: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No tienes permiso para esta acción.'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
    });
  });
}
