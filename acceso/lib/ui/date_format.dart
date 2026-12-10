/// Formato de fechas en español sin depender de `intl` ni de la inicialización
/// de locales (seguro en pruebas y en dispositivos sin datos de locale).
const List<String> _meses = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

const List<String> _dias = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];

/// "10 de diciembre de 2026".
String fechaLarga(DateTime d) =>
    '${d.day} de ${_meses[d.month - 1]} de ${d.year}';

/// "jueves 10 de diciembre".
String fechaConDia(DateTime d) =>
    '${_dias[d.weekday - 1]} ${d.day} de ${_meses[d.month - 1]}';

/// "dd/MM/yyyy".
String fechaCorta(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// "HH:mm".
String horaCorta(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Interpreta una fecha ISO del backend (a hora local); null si no es válida.
DateTime? parseFechaLocal(Object? raw) =>
    raw == null ? null : DateTime.tryParse(raw.toString())?.toLocal();

/// "yyyy-MM-dd".
String fechaIso(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
