import 'dart:typed_data';

/// Archivo xlsx descargado de `GET /reportes/lista-asistencia` (DEV-14).
class ListaAsistenciaArchivo {
  final Uint8List bytes;
  final String fileName;

  const ListaAsistenciaArchivo({required this.bytes, required this.fileName});

  /// Extrae `filename` de `Content-Disposition: attachment; filename="x.xlsx"`
  /// (también `filename*=UTF-8''x.xlsx`). Devuelve un nombre seguro para disco.
  static String nombreDesdeContentDisposition(
    String? header, {
    required String fallback,
  }) {
    String? name;
    if (header != null && header.isNotEmpty) {
      final star = RegExp(r"filename\*\s*=\s*[^']*''([^;]+)", caseSensitive: false)
          .firstMatch(header);
      if (star != null) {
        try {
          name = Uri.decodeComponent(star.group(1)!.trim());
        } catch (_) {
          name = star.group(1)!.trim();
        }
      } else {
        final plain = RegExp(r'filename\s*=\s*"?([^";]+)"?', caseSensitive: false)
            .firstMatch(header);
        name = plain?.group(1)?.trim();
      }
    }
    return sanitizarNombreArchivo(
      (name == null || name.isEmpty) ? fallback : name,
      fallback: fallback,
    );
  }

  /// Quita separadores de ruta y caracteres no seguros; garantiza extensión .xlsx.
  static String sanitizarNombreArchivo(String raw, {required String fallback}) {
    var n = raw.split('/').last.split('\\').last;
    n = n.replaceAll(RegExp(r'[^\w\-. ]', unicode: true), '_').trim();
    if (n.isEmpty || n == '.' || n == '..') n = fallback;
    if (!n.toLowerCase().endsWith('.xlsx')) n = '$n.xlsx';
    return n;
  }
}
