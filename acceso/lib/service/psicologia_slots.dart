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
List<BloqueDisponibilidad> aplanarDisponibilidad(List<Map<String, dynamic>> raw) {
  final out = <BloqueDisponibilidad>[];

  void agregar(
    Map<String, dynamic> bloque, {
    required String psicologoId,
    required String nombre,
    String? correo,
    String? imagen,
  }) {
    final ini = parseHoraAMinutos(bloque['hora_inicio'] ?? bloque['horaInicio']);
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
    final psicologoId = (p['psicologo_id'] ?? p['psicologoId'] ?? '').toString();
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

/// Franjas de [duracion] minutos dentro del [bloque] para [fecha] que:
/// - no se solapan con citas activas (no canceladas) de [citasExistentes] ese mismo día;
/// - si [fecha] es hoy, empiezan después de [ahora].
/// Devuelve vacío si la fecha no coincide con el día del bloque.
List<FranjaCita> franjasDisponibles({
  required BloqueDisponibilidad bloque,
  required DateTime fecha,
  List<Map<String, dynamic>> citasExistentes = const [],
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

  final ocupadas = <FranjaCita>[];
  for (final c in citasExistentes) {
    final estado = (c['estado'] ?? 'agendada').toString().toLowerCase();
    if (estado == 'cancelada') continue;
    if (_soloFecha(c['fecha']) != iso) continue;
    final ci = parseHoraAMinutos(c['hora_inicio'] ?? c['horaInicio']);
    final cf = parseHoraAMinutos(c['hora_fin'] ?? c['horaFin']);
    if (ci == null || cf == null) continue;
    ocupadas.add(FranjaCita(ci, cf));
  }

  final franjas = <FranjaCita>[];
  for (int ini = bloque.inicioMin;
      ini + duracion <= bloque.finMin;
      ini += duracion) {
    final fin = ini + duracion;
    if (dia == hoy && ini <= minutosAhora) continue;
    final solapa = ocupadas.any((o) => ini < o.finMin && fin > o.inicioMin);
    if (!solapa) franjas.add(FranjaCita(ini, fin));
  }
  return franjas;
}
