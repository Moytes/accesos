/// Tema visto en una clase en una fecha (DEV-15).
/// Contrato: `{"id":guid,"fecha":"yyyy-MM-dd","unidad":int,"tema":string}`.
class TemaClase {
  final String id;
  final String fecha; // yyyy-MM-dd
  final int unidad;
  final String tema;

  const TemaClase({
    required this.id,
    required this.fecha,
    required this.unidad,
    required this.tema,
  });

  factory TemaClase.fromJson(Map<String, dynamic> json) {
    final rawFecha = (json['fecha'] ?? '').toString();
    return TemaClase(
      id: (json['id'] ?? '').toString(),
      fecha: rawFecha.length >= 10 ? rawFecha.substring(0, 10) : rawFecha,
      unidad: (json['unidad'] as num?)?.toInt() ??
          int.tryParse((json['unidad'] ?? '').toString()) ??
          1,
      tema: (json['tema'] ?? '').toString(),
    );
  }

  /// Unidades distintas (ordenadas) presentes en [temas].
  static List<int> unidadesDe(Iterable<TemaClase> temas) {
    final set = temas.map((t) => t.unidad).toSet().toList()..sort();
    return set;
  }
}
