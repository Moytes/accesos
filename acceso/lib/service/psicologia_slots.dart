/// Lógica pura (sin Flutter) para aplanar la disponibilidad de psicólogos y
/// calcular franjas de cita (DEV-08).
///
/// Contrato de `GET /psicologia/disponibilidad`:
/// `[{psicologo_id, nombre, correo, imagen_url,
///    disponibilidad:[{id, dia_semana (1=lunes ISO), hora_inicio:"HH:mm:ss", hora_fin}]}]`
library;

/// Duración estándar de una cita psicológica en minutos (configurable).
const int kCitaDuracionMinutos = 50;

/// Horizonte máximo para agendar (días hacia adelante).
const int kCitaHorizonteDias = 90;

/// Bloque de atención de un psicólogo (una fila de disponibilidad).
class BloqueDisponibilidad {
  final String id;
  final String psicologoId;
  final String psicologoNombre;
  final String? correo;
  final String? imagenUrl;

  /// 1 = lunes ... 7 = domingo (ISO; coincide con `DateTime.weekday`).
  final int diaSemana;
  final int inicioMin;
  final int finMin;

  const BloqueDisponibilidad({
    required this.id,
    required this.psicologoId,
    required this.psicologoNombre,
    this.correo,
    this.imagenUrl,
    required this.diaSemana,
    required this.inicioMin,
    required this.finMin,
  });

  String get horaInicio => minutosAHora(inicioMin);
  String get horaFin => minutosAHora(finMin);

  /// ¿La fecha cae en el día de la semana del bloque?
  bool coincideConFecha(DateTime fecha) => fecha.weekday == diaSemana;
}

/// Una franja concreta dentro de un bloque (hora de inicio y fin de la cita).
class FranjaCita {
  final int inicioMin;
  final int finMin;
  const FranjaCita(this.inicioMin, this.finMin);

  String get inicio => minutosAHora(inicioMin);
  String get fin => minutosAHora(finMin);

  @override
  bool operator ==(Object other) =>
      other is FranjaCita &&
      other.inicioMin == inicioMin &&
      other.finMin == finMin;

  @override
  int get hashCode => Object.hash(inicioMin, finMin);

  @override
  String toString() => '$inicio-$fin';
}

/// "HH:mm" o "HH:mm:ss" -> minutos desde medianoche. `null` si es inválido.
int? parseHoraAMinutos(Object? raw) {
  final s = (raw ?? '').toString().trim();
  final m = RegExp(r'^(\d{1,2}):(\d{2})(?::\d{2})?').firstMatch(s);
  if (m == null) return null;
  final h = int.parse(m.group(1)!);
  final mi = int.parse(m.group(2)!);
  if (h > 24 || mi > 59) return null;
  return h * 60 + mi;
}

String minutosAHora(int minutos) {
  final h = (minutos ~/ 60).toString().padLeft(2, '0');
  final m = (minutos % 60).toString().padLeft(2, '0');
  return '$h:$m';
}

/// Convierte la respuesta anidada (o filas planas heredadas) en bloques por psicólogo.
List<BloqueDisponibilidad> aplanarDisponibilidad(
    List<Map<String, dynamic>> raw) {
  final out = <BloqueDisponibilidad>[];

  void agregar(
    Map<String, dynamic> bloque, {
    required String psicologoId,
    required String nombre,
    String? correo,
    String? imagen,
  }) {
    final ini =
        parseHoraAMinutos(bloque['hora_inicio'] ?? bloque['horaInicio']);
    final fin = parseHoraAMinutos(bloque['hora_fin'] ?? bloque['horaFin']);
    final dia = int.tryParse(
      (bloque['dia_semana'] ?? bloque['diaSemana'] ?? '').toString(),
    );
    final id = (bloque['id'] ?? '').toString();
    if (ini == null || fin == null || dia == null || dia < 1 || dia > 7) return;
    if (fin <= ini) return;
    out.add(
      BloqueDisponibilidad(
        id: id,
        psicologoId: psicologoId,
        psicologoNombre: nombre,
        correo: correo,
        imagenUrl: imagen,
        diaSemana: dia,
        inicioMin: ini,
        finMin: fin,
      ),
    );
  }

  for (final p in raw) {
    final psicologoId =
        (p['psicologo_id'] ?? p['psicologoId'] ?? '').toString();
    final nombre =
        (p['nombre'] ?? p['psicologo_nombre'] ?? 'Psicólogo').toString();
    final correo = p['correo']?.toString();
    final imagen = (p['imagen_url'] ?? p['imagenUrl'])?.toString();
    final lista = p['disponibilidad'];
    if (lista is List) {
      for (final b in lista.whereType<Map>()) {
        agregar(
          Map<String, dynamic>.from(b),
          psicologoId: psicologoId,
          nombre: nombre,
          correo: correo,
          imagen: imagen,
        );
      }
    } else if (p.containsKey('dia_semana') || p.containsKey('diaSemana')) {
      // Formato plano heredado: la fila ya es el bloque.
      agregar(
        p,
        psicologoId: psicologoId,
        nombre: nombre,
        correo: correo,
        imagen: imagen,
      );
    }
  }

  out.sort((a, b) {
    final byName = a.psicologoNombre.compareTo(b.psicologoNombre);
    if (byName != 0) return byName;
    final byDay = a.diaSemana.compareTo(b.diaSemana);
    return byDay != 0 ? byDay : a.inicioMin.compareTo(b.inicioMin);
  });
  return out;
}

/// Primera fecha (>= [desde]) que cae en el día de la semana del [bloque],
/// dentro del horizonte; `null` si no hay.
DateTime? proximaFechaValida(
  BloqueDisponibilidad bloque,
  DateTime desde, {
  int horizonteDias = kCitaHorizonteDias,
}) {
  final base = DateTime(desde.year, desde.month, desde.day);
  for (int i = 0; i <= horizonteDias; i++) {
    final d = base.add(Duration(days: i));
    if (bloque.coincideConFecha(d)) return d;
  }
  return null;
}

String _soloFecha(Object? raw) {
  final s = (raw ?? '').toString();
  return s.length >= 10 ? s.substring(0, 10) : s;
}

String formatoFechaIso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Horario ya ocupado de un psicólogo (una cita agendada de cualquier alumno).
/// Contrato de `GET /psicologia/psicologos/{id}/ocupados`:
/// `[{fecha:"yyyy-MM-dd", hora_inicio, hora_fin}]` (sin datos personales).
class HorarioOcupado {
  /// `yyyy-MM-dd`.
  final String fecha;
  final int inicioMin;
  final int finMin;
  const HorarioOcupado(this.fecha, this.inicioMin, this.finMin);

  bool solapaCon(int ini, int fin) => ini < finMin && fin > inicioMin;

  @override
  bool operator ==(Object other) =>
      other is HorarioOcupado &&
      other.fecha == fecha &&
      other.inicioMin == inicioMin &&
      other.finMin == finMin;

  @override
  int get hashCode => Object.hash(fecha, inicioMin, finMin);

  @override
  String toString() =>
      '$fecha ${minutosAHora(inicioMin)}-${minutosAHora(finMin)}';
}

/// Convierte la respuesta del endpoint de ocupados (filas inválidas se ignoran).
List<HorarioOcupado> parseHorariosOcupados(List<Map<String, dynamic>> raw) {
  final out = <HorarioOcupado>[];
  for (final r in raw) {
    final ini = parseHoraAMinutos(r['hora_inicio'] ?? r['horaInicio']);
    final fin = parseHoraAMinutos(r['hora_fin'] ?? r['horaFin']);
    final fecha = _soloFecha(r['fecha']);
    if (ini == null || fin == null || fecha.length != 10) continue;
    out.add(HorarioOcupado(fecha, ini, fin));
  }
  return out;
}

/// Citas activas (no canceladas) -> horarios ocupados. Se usa como respaldo
/// cuando el endpoint de ocupados no está disponible y para sumar las citas
/// propias del alumno.
List<HorarioOcupado> ocupadosDeCitas(
  List<Map<String, dynamic>> citas, {
  String? psicologoId,
}) {
  final out = <HorarioOcupado>[];
  for (final c in citas) {
    final estado = (c['estado'] ?? 'agendada').toString().toLowerCase();
    if (estado == 'cancelada') continue;
    if (psicologoId != null) {
      final id = (c['psicologo_id'] ?? c['psicologoId'] ?? '').toString();
      if (id.isNotEmpty && id != psicologoId) continue;
    }
    out.addAll(parseHorariosOcupados([c]));
  }
  return out;
}

/// Franjas de [duracion] minutos dentro del [bloque] para [fecha] que:
/// - no se solapan con citas activas (no canceladas) de [citasExistentes] ni con
///   [ocupados] (horarios ocupados por cualquier alumno) ese mismo día;
/// - si [fecha] es hoy, empiezan después de [ahora].
/// Devuelve vacío si la fecha no coincide con el día del bloque.
List<FranjaCita> franjasDisponibles({
  required BloqueDisponibilidad bloque,
  required DateTime fecha,
  List<Map<String, dynamic>> citasExistentes = const [],
  List<HorarioOcupado> ocupados = const [],
  int duracion = kCitaDuracionMinutos,
  DateTime? ahora,
}) {
  return franjasDelBloque(
    bloque: bloque,
    fecha: fecha,
    ocupados: [...ocupadosDeCitas(citasExistentes), ...ocupados],
    duracion: duracion,
    ahora: ahora,
  ).where((f) => !f.ocupada).map((f) => f.franja).toList();
}

/// Una franja de un día con su estado (libre u ocupada).
class FranjaEstado {
  final FranjaCita franja;
  final bool ocupada;
  const FranjaEstado(this.franja, this.ocupada);
}

/// Todas las franjas del [bloque] para [fecha], marcando las ocupadas. Las
/// franjas pasadas de hoy (y los días pasados) NO se incluyen.
List<FranjaEstado> franjasDelBloque({
  required BloqueDisponibilidad bloque,
  required DateTime fecha,
  List<HorarioOcupado> ocupados = const [],
  int duracion = kCitaDuracionMinutos,
  DateTime? ahora,
}) {
  if (!bloque.coincideConFecha(fecha)) return const [];
  final now = ahora ?? DateTime.now();
  final hoy = DateTime(now.year, now.month, now.day);
  final dia = DateTime(fecha.year, fecha.month, fecha.day);
  if (dia.isBefore(hoy)) return const [];
  final minutosAhora = now.hour * 60 + now.minute;
  final iso = formatoFechaIso(dia);
  final delDia = ocupados.where((o) => o.fecha == iso).toList();

  final franjas = <FranjaEstado>[];
  for (int ini = bloque.inicioMin;
      ini + duracion <= bloque.finMin;
      ini += duracion) {
    final fin = ini + duracion;
    if (dia == hoy && ini <= minutosAhora) continue;
    franjas.add(FranjaEstado(
      FranjaCita(ini, fin),
      delDia.any((o) => o.solapaCon(ini, fin)),
    ));
  }
  return franjas;
}

/// Franjas de [fecha] de TODOS los [bloques] de un psicólogo, ordenadas por
/// hora y sin duplicados.
List<FranjaEstado> franjasDelDia({
  required List<BloqueDisponibilidad> bloques,
  required DateTime fecha,
  List<HorarioOcupado> ocupados = const [],
  int duracion = kCitaDuracionMinutos,
  DateTime? ahora,
}) {
  final porInicio = <int, FranjaEstado>{};
  for (final b in bloques) {
    for (final f in franjasDelBloque(
      bloque: b,
      fecha: fecha,
      ocupados: ocupados,
      duracion: duracion,
      ahora: ahora,
    )) {
      porInicio.putIfAbsent(f.franja.inicioMin, () => f);
    }
  }
  final out = porInicio.values.toList()
    ..sort((a, b) => a.franja.inicioMin.compareTo(b.franja.inicioMin));
  return out;
}

/// Un día con atención de un psicólogo y cuántas franjas libres quedan.
class DiaDisponible {
  final DateTime fecha;
  final int libres;
  final int total;
  const DiaDisponible(this.fecha, this.libres, this.total);

  bool get completo => libres == 0;
}

/// Días (desde hoy hasta [horizonteDias]) en que el psicólogo atiende y aún
/// tienen franjas por ofrecer (hoy solo si quedan horas futuras).
List<DiaDisponible> diasDisponibles({
  required List<BloqueDisponibilidad> bloques,
  List<HorarioOcupado> ocupados = const [],
  int horizonteDias = kCitaHorizonteDias,
  int duracion = kCitaDuracionMinutos,
  DateTime? ahora,
}) {
  final now = ahora ?? DateTime.now();
  final base = DateTime(now.year, now.month, now.day);
  final out = <DiaDisponible>[];
  for (int i = 0; i <= horizonteDias; i++) {
    final d = DateTime(base.year, base.month, base.day + i);
    final franjas = franjasDelDia(
      bloques: bloques,
      fecha: d,
      ocupados: ocupados,
      duracion: duracion,
      ahora: now,
    );
    if (franjas.isEmpty) continue;
    out.add(DiaDisponible(
      d,
      franjas.where((f) => !f.ocupada).length,
      franjas.length,
    ));
  }
  return out;
}

const List<String> _nombresDia = [
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
  'Domingo',
];

/// 1 = Lunes ... 7 = Domingo.
String nombreDiaSemana(int dia) =>
    dia >= 1 && dia <= 7 ? _nombresDia[dia - 1] : 'Día $dia';

/// Un psicólogo con todos sus bloques de atención.
class PsicologoDisponible {
  final String id;
  final String nombre;
  final String? correo;
  final String? imagenUrl;
  final List<BloqueDisponibilidad> bloques;
  const PsicologoDisponible({
    required this.id,
    required this.nombre,
    this.correo,
    this.imagenUrl,
    required this.bloques,
  });

  /// "Lunes 09:00–13:00 · Miércoles 15:00–18:00" (ordenado por día y hora).
  String get resumenHorarios => bloques
      .map(
          (b) => '${nombreDiaSemana(b.diaSemana)} ${b.horaInicio}–${b.horaFin}')
      .join(' · ');

  /// Días de la semana en que atiende ("Lunes, Miércoles").
  List<String> get diasQueAtiende =>
      (bloques.map((b) => b.diaSemana).toSet().toList()..sort())
          .map(nombreDiaSemana)
          .toList();
}

/// Agrupa los bloques por psicólogo (uno por psicólogo, ordenados por nombre).
List<PsicologoDisponible> agruparPorPsicologo(
  List<BloqueDisponibilidad> bloques,
) {
  final porId = <String, List<BloqueDisponibilidad>>{};
  for (final b in bloques) {
    porId.putIfAbsent(b.psicologoId, () => []).add(b);
  }
  final out = <PsicologoDisponible>[];
  for (final e in porId.entries) {
    final lista = e.value
      ..sort((a, b) {
        final d = a.diaSemana.compareTo(b.diaSemana);
        return d != 0 ? d : a.inicioMin.compareTo(b.inicioMin);
      });
    final f = lista.first;
    out.add(PsicologoDisponible(
      id: e.key,
      nombre: f.psicologoNombre,
      correo: f.correo,
      imagenUrl: f.imagenUrl,
      bloques: lista,
    ));
  }
  out.sort((a, b) => a.nombre.compareTo(b.nombre));
  return out;
}

/// Iniciales para el avatar ("Dra. Ana Patricia Ruiz" -> "AP"); ignora títulos.
String inicialesDe(String nombre) {
  const titulos = {
    'dr',
    'dra',
    'lic',
    'mtro',
    'mtra',
    'psic',
    'ps',
    'ing',
    'prof',
    'profa',
    'mc',
  };
  final partes = nombre
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .where((p) => !titulos.contains(p.toLowerCase().replaceAll('.', '')))
      .toList();
  if (partes.isEmpty) return '?';
  final a = partes.first[0].toUpperCase();
  final b = partes.length > 1 ? partes[1][0].toUpperCase() : '';
  return '$a$b';
}

/// Cita psicológica lista para mostrar (alumno o psicólogo).
class CitaPsicologica {
  final String id;
  final String psicologoId;
  final String? psicologoNombre;
  final String? psicologoCorreo;
  final String? alumnoNombre;
  final String? alumnoMatricula;
  final DateTime? fecha;
  final int inicioMin;
  final int finMin;

  /// `agendada | cancelada | completada | no_asistio`.
  final String estado;
  final String? motivo;
  final String? motivoCancelacion;
  final bool esSeguimiento;

  const CitaPsicologica({
    required this.id,
    required this.psicologoId,
    this.psicologoNombre,
    this.psicologoCorreo,
    this.alumnoNombre,
    this.alumnoMatricula,
    required this.fecha,
    required this.inicioMin,
    required this.finMin,
    required this.estado,
    this.motivo,
    this.motivoCancelacion,
    this.esSeguimiento = false,
  });

  factory CitaPsicologica.fromJson(Map<String, dynamic> j) {
    String? s(Object? v) {
      final t = v?.toString().trim();
      return (t == null || t.isEmpty) ? null : t;
    }

    final f = _soloFecha(j['fecha']);
    final partes = f.split('-');
    DateTime? fecha;
    if (partes.length == 3) {
      final y = int.tryParse(partes[0]);
      final m = int.tryParse(partes[1]);
      final d = int.tryParse(partes[2]);
      if (y != null && m != null && d != null) fecha = DateTime(y, m, d);
    }
    final ini = parseHoraAMinutos(j['hora_inicio'] ?? j['horaInicio']) ?? 0;
    final fin = parseHoraAMinutos(j['hora_fin'] ?? j['horaFin']) ??
        (ini + kCitaDuracionMinutos);
    return CitaPsicologica(
      id: (j['id'] ?? '').toString(),
      psicologoId: (j['psicologo_id'] ?? j['psicologoId'] ?? '').toString(),
      psicologoNombre: s(j['psicologo_nombre'] ?? j['psicologoNombre']),
      psicologoCorreo: s(j['psicologo_correo'] ?? j['psicologoCorreo']),
      alumnoNombre: s(j['alumno_nombre'] ?? j['alumnoNombre']),
      alumnoMatricula: s(j['alumno_matricula'] ?? j['alumnoMatricula']),
      fecha: fecha,
      inicioMin: ini,
      finMin: fin,
      estado: (j['estado'] ?? 'agendada').toString().toLowerCase(),
      motivo: s(j['motivo']),
      motivoCancelacion: s(j['motivo_cancelacion'] ?? j['motivoCancelacion']),
      esSeguimiento: j['es_seguimiento'] == true || j['esSeguimiento'] == true,
    );
  }

  bool get agendada => estado == 'agendada';
  int get duracionMin => finMin > inicioMin ? finMin - inicioMin : 0;

  /// "10:00 – 10:50".
  String get horario => '${minutosAHora(inicioMin)} – ${minutosAHora(finMin)}';

  DateTime? get inicio => fecha == null
      ? null
      : DateTime(fecha!.year, fecha!.month, fecha!.day, inicioMin ~/ 60,
          inicioMin % 60);
  DateTime? get fin => fecha == null
      ? null
      : DateTime(
          fecha!.year, fecha!.month, fecha!.day, finMin ~/ 60, finMin % 60);

  /// Agendada y que aún no termina.
  bool esProxima(DateTime ahora) =>
      agendada && fin != null && fin!.isAfter(ahora);
}

/// Orden cronológico (por inicio; sin fecha al final).
int compararCitas(CitaPsicologica a, CitaPsicologica b) {
  final ai = a.inicio, bi = b.inicio;
  if (ai == null && bi == null) return 0;
  if (ai == null) return 1;
  if (bi == null) return -1;
  return ai.compareTo(bi);
}

/// Citas del alumno separadas en "próxima", "próximas" (el resto de las
/// agendadas futuras, ascendente) e "historial" (todo lo demás, descendente).
class CitasAlumnoAgrupadas {
  final CitaPsicologica? proxima;
  final List<CitaPsicologica> proximas;
  final List<CitaPsicologica> historial;
  const CitasAlumnoAgrupadas(this.proxima, this.proximas, this.historial);
}

CitasAlumnoAgrupadas agruparCitasAlumno(
  List<CitaPsicologica> citas, {
  DateTime? ahora,
}) {
  final now = ahora ?? DateTime.now();
  final futuras = citas.where((c) => c.esProxima(now)).toList()
    ..sort(compararCitas);
  final historial = citas.where((c) => !c.esProxima(now)).toList()
    ..sort((a, b) => compararCitas(b, a));
  return CitasAlumnoAgrupadas(
    futuras.isEmpty ? null : futuras.first,
    futuras.length > 1 ? futuras.sublist(1) : const [],
    historial,
  );
}

/// Filtro de la agenda del psicólogo.
enum FiltroAgenda { proximas, todas, historial }

/// Citas de la agenda según el [filtro]. "Próximas" = agendadas de hoy en
/// adelante (el día de hoy completo, para poder cerrarlas); "Historial" = el
/// resto (días pasados o con estado final).
List<CitaPsicologica> filtrarAgenda(
  List<CitaPsicologica> citas,
  FiltroAgenda filtro, {
  DateTime? ahora,
}) {
  final now = ahora ?? DateTime.now();
  final hoy = DateTime(now.year, now.month, now.day);
  bool proxima(CitaPsicologica c) =>
      c.agendada && c.fecha != null && !c.fecha!.isBefore(hoy);
  return switch (filtro) {
    FiltroAgenda.todas => List.of(citas),
    FiltroAgenda.proximas => citas.where(proxima).toList(),
    FiltroAgenda.historial => citas.where((c) => !proxima(c)).toList(),
  };
}

/// Citas agrupadas por día (clave: fecha sin hora), cada día ordenado por hora.
Map<DateTime, List<CitaPsicologica>> agruparCitasPorDia(
  List<CitaPsicologica> citas,
) {
  final out = <DateTime, List<CitaPsicologica>>{};
  for (final c in citas) {
    final f = c.fecha;
    if (f == null) continue;
    out.putIfAbsent(DateTime(f.year, f.month, f.day), () => []).add(c);
  }
  for (final l in out.values) {
    l.sort(compararCitas);
  }
  return out;
}

/// Cuántas citas no canceladas hay en [dia].
int citasActivasEnDia(List<CitaPsicologica> citas, DateTime dia) => citas
    .where((c) =>
        c.estado != 'cancelada' &&
        c.fecha != null &&
        c.fecha!.year == dia.year &&
        c.fecha!.month == dia.month &&
        c.fecha!.day == dia.day)
    .length;

/// Lunes de la semana de [d] (sin hora).
DateTime inicioDeSemana(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - 1));

/// Cuántas citas no canceladas caen en la semana (lunes a domingo) de [ref].
int citasActivasEnSemana(List<CitaPsicologica> citas, DateTime ref) {
  final ini = inicioDeSemana(ref);
  final fin = DateTime(ini.year, ini.month, ini.day + 7);
  return citas
      .where((c) =>
          c.estado != 'cancelada' &&
          c.fecha != null &&
          !c.fecha!.isBefore(ini) &&
          c.fecha!.isBefore(fin))
      .length;
}
