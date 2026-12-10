/// Alumno con asistencia por debajo del umbral (GET
/// /academico/tutores/{id}/alertas-faltas). Solo lectura.
class MateriaEnRiesgo {
  const MateriaEnRiesgo({
    required this.claseId,
    required this.materia,
    required this.porcentaje,
    required this.faltas,
  });

  final String claseId;
  final String materia;
  final double porcentaje;
  final int faltas;

  factory MateriaEnRiesgo.fromJson(Map<String, dynamic> j) => MateriaEnRiesgo(
        claseId: (j['clase_id'] ?? '').toString(),
        materia: (j['materia'] ?? 'Materia').toString(),
        porcentaje: (j['porcentaje'] as num?)?.toDouble() ?? 0,
        faltas: (j['faltas'] as num?)?.toInt() ?? 0,
      );
}

class AlumnoEnRiesgo {
  const AlumnoEnRiesgo({
    required this.id,
    required this.nombre,
    required this.matricula,
    required this.grupo,
    required this.porcentajeGlobal,
    required this.totalSesiones,
    required this.faltas,
    required this.retardos,
    required this.materiasEnRiesgo,
  });

  final String id;
  final String nombre;
  final String? matricula;
  final String grupo;
  final double porcentajeGlobal;
  final int totalSesiones;
  final int faltas;
  final int retardos;
  final List<MateriaEnRiesgo> materiasEnRiesgo;

  /// Clase de la materia más crítica (el backend ordena de menor a mayor %);
  /// con ella se abre la ficha de solo lectura.
  String? get claseIdPrincipal =>
      materiasEnRiesgo.isEmpty ? null : materiasEnRiesgo.first.claseId;

  String? get materiaPrincipal =>
      materiasEnRiesgo.isEmpty ? null : materiasEnRiesgo.first.materia;

  factory AlumnoEnRiesgo.fromJson(Map<String, dynamic> j) => AlumnoEnRiesgo(
        id: (j['id'] ?? '').toString(),
        nombre: (j['nombre'] ?? 'Sin nombre').toString(),
        matricula: j['matricula']?.toString(),
        grupo: (j['grupo'] ?? '').toString(),
        porcentajeGlobal: (j['porcentaje_global'] as num?)?.toDouble() ?? 0,
        totalSesiones: (j['total_sesiones'] as num?)?.toInt() ?? 0,
        faltas: (j['faltas'] as num?)?.toInt() ?? 0,
        retardos: (j['retardos'] as num?)?.toInt() ?? 0,
        materiasEnRiesgo: ((j['materias_en_riesgo'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => MateriaEnRiesgo.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}
