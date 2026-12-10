# Rediseño de UI por roles (Alumno, Profesor, Tutor)

Rama `feat/rediseno-ui-roles` (punto de partida: tag `pre-rediseno-ui`). Admin, Administrativo,
Seguridad, Marketing y Psicólogo NO se rediseñaron; sus goldens de línea base vigilan que el tema
global no los altere.

## Sistema de diseño
- **Tema** (`lib/theme/`): `AppTheme.light()` (Material 3, `ColorScheme.fromSeed` fidelity con los
  roles fijados a la paleta institucional de `AppColors`), `AppSemanticColors` (ThemeExtension para
  estados), `AppSpacing`/`AppRadius`/`AppLayout` (4/8/12/16/24/32/48, radios 8/12/16/28, anchos
  máx. 840 y 560) y `AppFontSize` (escala M3: 11/12/14/16/22/24/36). `app_colors.dart` no cambia.
- **Regla de estado**: nunca solo color; siempre ícono + etiqueta (`StatusChip`). Los acentos
  naranja/rojo no cumplen 4.5:1 como texto: el texto de las etiquetas usa #003366 o verde oscuro.
- **Componentes** (`lib/ui/`, se importan con `ui/ui.dart`): `WindowSizeClass` (compact <600,
  medium 600-839, expanded 840-1199, large >=1200), `RoleShell` (NavigationBar/Rail + SessionWrapper
  + cambio de rol), `AppTopBar` (máx. 2 acciones visibles), `ContentFrame`, `SectionHeader`,
  `KpiCard`/`KpiGrid`, `AppListTile` (>=56 dp), `StatusChip` (asistencia, justificante, cita,
  nivel, custom), `PrimaryButton`/`SecondaryButton` (>=48 dp), `AppTextField`, `AsyncView`
  (carga/vacío/error con Reintentar/caché), `AppDialog`, `AppBottomSheet`, `ConfirmLogoutDialog`,
  `ResponsiveTable` (tarjetas en compact, tabla con primera columna anclada desde 600).
- En pantallas rediseñadas: sin colores hex a mano, sin `withOpacity`, sin `print`, tooltips en los
  botones de ícono y objetivos táctiles >= 48 dp.

## Navegación por rol (`lib/navigation/shells/`)
| Rol | Destinos | "Más" |
|---|---|---|
| Alumno | Inicio · Asistencia · Justificantes · Avisos · Más | Kárdex, Psicología (mis citas), Noticias, Mis registros (sin exportar), Perfil, Cerrar sesión |
| Profesor | Hoy · Clases · Justificantes · Avisos · Más | Solicitar salón, Noticias, Perfil, Cerrar sesión |
| Tutor | Inicio · Grupos · Justificantes · Más | Noticias, Perfil, Cerrar sesión |

`NavigationBar` en <600 dp y `NavigationRail` desde 600 (extendida desde 1200). `AsistenciasScreen`,
`ProfessorDashboard` y `TutorScreen` conservan nombre y parámetros y delegan en su shell.

## Qué ve cada rol
- **Alumno**: saludo, QR "para pase de lista", KPIs de asistencia global y materias en riesgo,
  avisos sin leer, justificantes en curso, próxima clase (horario semanal del grupo); asistencia por
  materia con detalle (P/R/F/J, regla de asistencia, "Justificar"); justificantes con formulario por
  pasos; QR adaptativo con cuenta regresiva accesible.
- **Profesor**: clases de hoy con estado de sesión y accesos (Pase QR de clase, Pasar lista, Tema
  del día), "QR para iniciar o cerrar clase", justificantes por dictaminar; panel de clase con
  pestañas Asistencia · Temas · Calificaciones · Alumnos · Justificantes; tabla de asistencia
  (por fecha con P/R/F en compact; tabla en pantallas anchas; sin "justificado"); avisos; salones.
- **Tutor** (solo lectura): grupos → materias → asistencia "Solo consulta", ficha del alumno
  (estadísticas, inasistencias, kárdex), bandeja de justificantes (Pendientes por defecto; el
  rechazo exige motivo), descarga de lista oficial. No tiene avisos, salón, psicología, QR ni
  edición de asistencia/temas.
- **Alertas de faltas (Tutor)**: el Inicio muestra el KPI "Alumnos en riesgo" y hasta 5 alumnos
  (nombre, grupo · materia más crítica, % y `StatusChip` de nivel); "Ver todos" abre
  `AlumnosRiesgoScreen` (lista completa con filtro por grupo) y cada fila abre la ficha de solo
  lectura (`FichaAlumnoLecturaScreen`, con la clase de la materia más crítica). Usa UNA llamada:
  `GET /academico/tutores/{tutorId}/alertas-faltas?umbral=80` (`ApiService.getAlertasFaltasTutorResult`,
  modelo `lib/models/alumno_riesgo.dart`). El % lo calcula el backend (presente + retardo +
  justificado sobre sesiones no pendientes, periodo activo). Estados con `AsyncView` (carga, vacío,
  error con Reintentar, aviso de caché).
- **Barras superiores**: las pantallas internas de Alumno/Profesor (detalle de aviso, avisos,
  calificaciones y kárdex, temas, alumnos de la materia, detalle de asistencia, citas de
  psicología) usan `AppTopBar`. Quedan con `AppBar` directo solo las compartidas con roles no
  rediseñados (Noticias, Horario semanal de Admin, Marketing, Psicólogo, Admin y Seguridad).
- **Predicción de asistencia** (`prediccion_alumno_screen.dart`): estilo claro del tema (tarjetas,
  tokens, `StatusChip` de nivel); la red neuronal y el cálculo no cambian.

## Pruebas
Todo desde `acceso/`:
- Normales: `flutter test` (los goldens "antes", "después" y el estricto con tag se omiten).
- Estrictas de overflow: están activas para Alumno, Profesor y Tutor dentro de
  `test/ui/responsive_baseline_test.dart` (5 tamaños x 3 escalas por pantalla).
- Alertas de faltas del Tutor: `test/ui/tutor/alertas_faltas_test.dart` (tarjeta, "Ver todos", filtro,
  ficha, vacío/error a 1.3x y 2.0x); el harness simula el endpoint con `kAlertasFaltasEjemplo`.
- Reporte de desbordes: `flutter test test/ui/responsive_baseline_test.dart --plain-name "línea base"`
  regenera `test/ui/baseline_report.md`.
- Goldens de línea base (roles no rediseñados):
  `flutter test test/ui/goldens_baseline_test.dart`; regenerar solo con aprobación:
  `flutter test --update-goldens test/ui/goldens_baseline_test.dart`.
- Goldens "antes" (referencia previa):
  `flutter test --run-skipped --tags goldens-antes --update-goldens test/ui/goldens_antes_test.dart`.
- Goldens "después" (Inicio de Alumno, Profesor y Tutor, 360x800 y 1024x768):
  `flutter test --run-skipped --tags goldens-despues --update-goldens test/ui/goldens_despues_test.dart`.
- Flujos y accesibilidad por rol: `test/ui/alumno`, `test/ui/profesor`, `test/ui/tutor`,
  `test/ui/shells`, `test/ui/components`, `test/ui/theme_test.dart`.

Detalles de fuentes y tolerancia de goldens: `test/ui/README_GOLDENS.md`.
