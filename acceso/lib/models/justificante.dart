/// Modelo tipado de justificante y de sus sesiones (detalles por materia/fecha).
///
/// `fromJson` es tolerante: acepta snake_case y camelCase, CSV o listas, y
/// valores nulos. Contrato real del backend:
/// `{ id, user_id, titulo, asunto, imagen_url, estado_tutor, tutor_nombre,
///    fecha_envio, clases_ids, fechas_faltas, estado, users: {...},
///    detalles: [...], clases_del_profesor: [...] }`.
library;

String _s(Object? v) => v?.toString().trim() ?? '';

String? _sn(Object? v) {
  final s = _s(v);
  return s.isEmpty ? null : s;
}

List<String> _lista(Object? raw) {
  if (raw == null) return const [];
  final it =
      raw is Iterable ? raw.map((e) => e.toString()) : _s(raw).split(',');
  return it.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
}

Object? _pick(Map m, List<String> keys) {
  for (final k in keys) {
    if (m[k] != null) return m[k];
  }
  return null;
}

DateTime? _fechaSolo(String raw) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(raw);
  if (m == null) return null;
  return DateTime(
      int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
}

/// Estados del dictamen de una sesión por el profesor.
const String kSesionPendiente = 'pendiente';
const String kSesionAplicada = 'aplicado';
const String kSesionRechazada = 'rechazado';

/// Una sesión (materia + fecha de falta) de un justificante.
class JustificanteSesion {
  const JustificanteSesion({
    required this.id,
    required this.claseId,
    required this.materia,
    required this.grupo,
    required this.fechaFalta,
    required this.estadoProfesor,
    this.profesorId,
    this.profesorComentario,
    this.fechaRevisionProfesor,
  });

  final String id;
  final String claseId;
  final String materia;
  final String grupo;

  /// 'yyyy-MM-dd' tal como llega del backend.
  final String fechaFalta;
  final String estadoProfesor;
  final String? profesorId;
  final String? profesorComentario;
  final DateTime? fechaRevisionProfesor;

  factory JustificanteSesion.fromJson(Map<dynamic, dynamic> j) {
    final estado =
        _s(_pick(j, ['estado_profesor', 'estadoProfesor'])).toLowerCase();
    return JustificanteSesion(
      id: _s(j['id']),
      claseId: _s(_pick(j, ['clase_id', 'claseId', 'materia_id'])),
      materia: _s(_pick(j, ['materia', 'materia_nombre', 'materiaNombre'])),
      grupo: _s(j['grupo']),
      fechaFalta: _s(_pick(j, ['fecha_falta', 'fechaFalta'])),
      estadoProfesor: estado.isEmpty ? kSesionPendiente : estado,
      profesorId: _sn(_pick(j, ['profesor_id', 'profesorId'])),
      profesorComentario: _sn(_pick(j, [
        'profesor_comentario',
        'profesorComentario',
        'comentario_profesor',
        'comentarioProfesor'
      ])),
      fechaRevisionProfesor: DateTime.tryParse(_s(
              _pick(j, ['fecha_revision_profesor', 'fechaRevisionProfesor'])))
          ?.toLocal(),
    );
  }

  /// Fecha de la falta (medianoche local) o null si no es válida.
  DateTime? get fecha => _fechaSolo(fechaFalta);

  bool get pendiente => estadoProfesor == kSesionPendiente;
  bool get aplicada => estadoProfesor == kSesionAplicada;
  bool get rechazada => estadoProfesor == kSesionRechazada;
  bool get dictaminada => !pendiente;

  /// "Materia · Grupo" (omite lo que falte).
  String get etiqueta => [
        if (materia.isNotEmpty) materia,
        if (grupo.isNotEmpty) grupo,
      ].join(' · ');

  JustificanteSesion copyWith({
    String? estadoProfesor,
    String? profesorComentario,
  }) =>
      JustificanteSesion(
        id: id,
        claseId: claseId,
        materia: materia,
        grupo: grupo,
        fechaFalta: fechaFalta,
        estadoProfesor: estadoProfesor ?? this.estadoProfesor,
        profesorId: profesorId,
        profesorComentario: profesorComentario ?? this.profesorComentario,
        fechaRevisionProfesor: fechaRevisionProfesor,
      );
}

/// Fase global de un justificante desde la óptica del alumno (combina la
/// revisión del tutor con el dictamen de cada profesor).
enum FaseJustificante {
  revisionTutor,
  rechazadoTutor,
  aprobadoTutor,
  enDictamen,
  justificado,
  dictamenParcial,
  rechazado,
}

/// Justificante completo con datos del alumno y sus sesiones.
class Justificante {
  const Justificante({
    required this.id,
    required this.alumnoId,
    required this.userId,
    required this.titulo,
    required this.asunto,
    required this.evidencias,
    required this.estadoTutor,
    required this.estado,
    required this.clasesIds,
    required this.fechasFaltas,
    required this.alumnoNombre,
    required this.matricula,
    required this.grupo,
    required this.sesiones,
    required this.clasesDelProfesor,
    this.correo,
    this.tutorId,
    this.tutorNombre,
    this.tutorComentario,
    this.fechaEnvio,
    this.fechaRevision,
  });

  final String id;
  final String alumnoId;
  final String userId;
  final String titulo;
  final String asunto;
  final List<String> evidencias;

  /// 'pendiente' | 'aprobado' | 'rechazado' (revisión del tutor).
  final String estadoTutor;

  /// Estado sintético global del backend.
  final String estado;
  final String? tutorId;
  final String? tutorNombre;
  final String? tutorComentario;
  final DateTime? fechaEnvio;
  final DateTime? fechaRevision;
  final List<String> clasesIds;
  final List<String> fechasFaltas;
  final String alumnoNombre;
  final String matricula;
  final String grupo;
  final String? correo;
  final List<JustificanteSesion> sesiones;

  /// Ids de las clases del profesor (solo en el endpoint del profesor).
  final List<String> clasesDelProfesor;

  factory Justificante.fromJson(Map<dynamic, dynamic> j) {
    final rawUsers = j['users'] ?? j['alumno'];
    final u = rawUsers is Map ? rawUsers : const {};
    final estado = _s(j['estado']).toLowerCase();
    var estadoTutor =
        _s(_pick(j, ['estado_tutor', 'estadoTutor'])).toLowerCase();
    if (estadoTutor.isEmpty) {
      // Respaldo con el estado sintético (respuestas antiguas).
      estadoTutor = switch (estado) {
        'aprobado' || 'aplicado' || 'rechazado_profesor' => 'aprobado',
        'rechazado' => 'rechazado',
        _ => 'pendiente',
      };
    }
    final detalles = j['detalles'];
    final clases = _pick(j, ['clases_del_profesor', 'clasesDelProfesor']);
    final nombre = _s(_pick(u, ['nombre'])).isNotEmpty
        ? _s(u['nombre'])
        : _s(_pick(j, ['alumno_nombre', 'alumnoNombre']));
    final fechasRaw = _pick(j, ['fechas_faltas', 'fechasFaltas']);
    final sesiones = detalles is List
        ? detalles.whereType<Map>().map(JustificanteSesion.fromJson).toList()
        : <JustificanteSesion>[];
    return Justificante(
      id: _s(j['id']),
      alumnoId: _s(_pick(j, ['alumno_id', 'alumnoId'])),
      userId: _s(_pick(j, ['user_id', 'userId'])),
      titulo: _s(j['titulo']),
      asunto: _s(j['asunto']),
      evidencias: _lista(_pick(j, [
        'imagen_url',
        'imagenes_urls',
        'imagenesUrls',
        'evidencia_url',
      ])),
      estadoTutor: estadoTutor,
      estado: estado,
      tutorId: _sn(_pick(j, ['tutor_id', 'tutorId'])),
      tutorNombre: _sn(_pick(j, ['tutor_nombre', 'tutorNombre'])),
      tutorComentario: _sn(_pick(j, [
        'tutor_comentario',
        'tutorComentario',
        'comentario_tutor',
        'comentarioTutor'
      ])),
      fechaEnvio: DateTime.tryParse(
          _s(_pick(j, ['fecha_envio', 'fechaEnvio', 'created_at'])))?.toLocal(),
      fechaRevision:
          DateTime.tryParse(_s(_pick(j, ['fecha_revision', 'fechaRevision'])))
              ?.toLocal(),
      clasesIds: _lista(_pick(j, ['clases_ids', 'clasesIds', 'clase_ids'])),
      fechasFaltas: _lista(fechasRaw),
      alumnoNombre: nombre,
      matricula: _s(_pick(u, ['matricula'])).isNotEmpty
          ? _s(u['matricula'])
          : _s(j['matricula']),
      grupo:
          _s(_pick(u, ['grupo'])).isNotEmpty ? _s(u['grupo']) : _s(j['grupo']),
      correo: _sn(_pick(u, ['correo', 'email'])),
      sesiones: sesiones,
      clasesDelProfesor: clases is List
          ? clases
              .map((e) => e is Map
                  ? _s(_pick(e, ['clase_id', 'claseId', 'id']))
                  : e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList()
          : const [],
    );
  }

  static List<Justificante> fromJsonList(Iterable<Map<String, dynamic>> l) =>
      l.map(Justificante.fromJson).toList();

  // ── Getters útiles ────────────────────────────────────────────────────────

  String get nombreMostrar => alumnoNombre.isEmpty ? 'Alumno' : alumnoNombre;
  String get tituloMostrar => titulo.isEmpty ? 'Justificante' : titulo;

  /// Iniciales (máx. 2) para el avatar.
  String get iniciales {
    final partes =
        alumnoNombre.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (partes.isEmpty) return 'A';
    final a = partes.first[0];
    final b = partes.length > 1 ? partes[1][0] : '';
    return (a + b).toUpperCase();
  }

  /// "Matrícula · Grupo" (omite lo que falte).
  String get matriculaGrupo => [
        if (matricula.isNotEmpty) matricula,
        if (grupo.isNotEmpty) grupo,
      ].join(' · ');

  bool get tutorPendiente => estadoTutor == 'pendiente';
  bool get tutorAprobado => estadoTutor == 'aprobado';
  bool get tutorRechazado => estadoTutor == 'rechazado';

  /// Fechas de falta ordenadas: de las sesiones o, si no hay, de `fechas_faltas`.
  List<DateTime> get fechasOrdenadas {
    final set = <DateTime>{
      for (final s in sesiones)
        if (s.fecha != null) s.fecha!,
      if (sesiones.isEmpty)
        for (final f in fechasFaltas)
          if (_fechaSolo(f) != null) _fechaSolo(f)!,
    };
    return set.toList()..sort();
  }

  /// Materias distintas (por nombre) de las sesiones.
  List<String> get materiasDistintas {
    final out = <String>[];
    for (final s in sesiones) {
      if (s.materia.isNotEmpty && !out.contains(s.materia)) out.add(s.materia);
    }
    return out;
  }

  int get totalSesiones => sesiones.length;
  int get pendientes => sesiones.where((s) => s.pendiente).length;
  int get aplicadas => sesiones.where((s) => s.aplicada).length;
  int get rechazadas => sesiones.where((s) => s.rechazada).length;
  int get dictaminadas => sesiones.where((s) => s.dictaminada).length;

  /// Fase global: el estado sintético del backend vale 'aprobado' mientras
  /// queden sesiones por dictaminar, por eso se calcula con las sesiones.
  FaseJustificante get fase {
    if (tutorPendiente) return FaseJustificante.revisionTutor;
    if (tutorRechazado) return FaseJustificante.rechazadoTutor;
    final n = totalSesiones;
    if (n == 0) {
      return switch (estado) {
        'aplicado' => FaseJustificante.justificado,
        'rechazado_profesor' => FaseJustificante.rechazado,
        _ => FaseJustificante.aprobadoTutor,
      };
    }
    if (pendientes > 0) return FaseJustificante.enDictamen;
    if (rechazadas == 0) return FaseJustificante.justificado;
    return rechazadas == n
        ? FaseJustificante.rechazado
        : FaseJustificante.dictamenParcial;
  }

  /// "1 de 2 materias" (o "sesiones" si una materia tiene varias fechas).
  String get progresoDictamen {
    final unidad = materiasDistintas.length == totalSesiones
        ? (totalSesiones == 1 ? 'materia' : 'materias')
        : (totalSesiones == 1 ? 'sesión' : 'sesiones');
    return '$dictaminadas de $totalSesiones $unidad';
  }

  /// "3 sesiones · 2 materias".
  String get resumenSesiones {
    final n = totalSesiones;
    final m = materiasDistintas.length;
    String pl(int k, String s, String p) => '$k ${k == 1 ? s : p}';
    if (n == 0) {
      final f = fechasFaltas.length;
      return f == 0 ? 'Sin sesiones' : pl(f, 'día', 'días');
    }
    return m == 0
        ? pl(n, 'sesión', 'sesiones')
        : '${pl(n, 'sesión', 'sesiones')} · ${pl(m, 'materia', 'materias')}';
  }

  /// Rango legible de fechas ("23–25 nov 2026").
  /// Se calcula en la capa de UI con `rangoFechas(fechasOrdenadas)`.

  /// Sesiones de las clases indicadas (filtro estricto).
  List<JustificanteSesion> sesionesDe(Iterable<String> claseIds) {
    final ids = claseIds.toSet();
    return sesiones.where((s) => ids.contains(s.claseId)).toList();
  }

  /// Sesiones del profesor: filtra por `clases_del_profesor` (defensa en
  /// profundidad). Si el backend no envía esa lista se asume ya filtrado.
  List<JustificanteSesion> get sesionesPropias =>
      clasesDelProfesor.isEmpty ? sesiones : sesionesDe(clasesDelProfesor);

  Justificante conSesiones(List<JustificanteSesion> nuevas) => Justificante(
        id: id,
        alumnoId: alumnoId,
        userId: userId,
        titulo: titulo,
        asunto: asunto,
        evidencias: evidencias,
        estadoTutor: estadoTutor,
        estado: estado,
        clasesIds: clasesIds,
        fechasFaltas: fechasFaltas,
        alumnoNombre: alumnoNombre,
        matricula: matricula,
        grupo: grupo,
        sesiones: nuevas,
        clasesDelProfesor: clasesDelProfesor,
        correo: correo,
        tutorId: tutorId,
        tutorNombre: tutorNombre,
        tutorComentario: tutorComentario,
        fechaEnvio: fechaEnvio,
        fechaRevision: fechaRevision,
      );
}
