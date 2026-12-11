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

const List<String> _mesesCortos = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

/// "23 nov 2026".
String fechaMes(DateTime d) =>
    '${d.day} ${_mesesCortos[d.month - 1]} ${d.year}';

/// "Jueves 10 de diciembre" (primera letra en mayúscula).
String fechaConDiaCap(DateTime d) {
  final s = fechaConDia(d);
  return s[0].toUpperCase() + s.substring(1);
}

/// Rango legible: "23 nov 2026", "23–25 nov 2026", "28 nov – 2 dic 2026" o
/// "28 dic 2026 – 2 ene 2027". Vacío si no hay fechas.
String rangoFechas(Iterable<DateTime> fechas) {
  final l = fechas.toList()..sort();
  if (l.isEmpty) return '';
  final a = l.first;
  final b = l.last;
  if (a.year == b.year && a.month == b.month && a.day == b.day) {
    return fechaMes(a);
  }
  if (a.year == b.year && a.month == b.month) {
    return '${a.day}–${b.day} ${_mesesCortos[a.month - 1]} ${a.year}';
  }
  if (a.year == b.year) {
    return '${a.day} ${_mesesCortos[a.month - 1]} – '
        '${b.day} ${_mesesCortos[b.month - 1]} ${a.year}';
  }
  return '${fechaMes(a)} – ${fechaMes(b)}';
}
