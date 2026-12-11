/// Normaliza las URLs de evidencia de un justificante a un CSV: el backend puede
/// devolver una lista JSON, una cadena CSV o nulo (una lista vacía NO debe
/// terminar como la cadena "[]").
String evidenciaCsv(Map<String, dynamic> j) {
  final raw = j['imagen_url'] ??
      j['imagenes_urls'] ??
      j['imagenesUrls'] ??
      j['evidencia_url'];
  if (raw == null) return '';
  if (raw is List) {
    return raw
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .join(',');
  }
  return raw.toString().trim();
}
