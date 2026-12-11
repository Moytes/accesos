# Línea base de desbordes (Fase 0 - rediseño UI)

Generado por `test/ui/responsive_baseline_test.dart` (harness: `test/ui/responsive_harness.dart`). Documenta el estado ACTUAL, antes de rediseñar.

- Tamaños lógicos: 320x568, 360x800, 412x915, 600x960, 1024x768
- Escalas de texto: 1.0, 1.3, 2.0
- Mecanismo: `tester.view.physicalSize` (DPR 1.0) + `tester.platformDispatcher.textScaleFactorTestValue`.
- Datos: MockClient con datos de ejemplo por rol (nombres largos a propósito). Fuente de medición: Roboto (SDK) (con Ahem cada glifo mide 1 em y los desbordes se sobreestiman).

**Combinaciones: 720. Con overflow: 0. Hallazgos únicos por combinación (suma): 0.**

Para regenerar: `flutter test test/ui/responsive_baseline_test.dart`.

## Resumen (n.º de desbordes; OK = 0) por pantalla x tamaño

Cada celda: escala 1.0 / 1.3 / 2.0.

| Pantalla | 320x568 | 360x800 | 412x915 | 600x960 | 1024x768 |
|---|---|---|---|---|---|
| Inicio Alumno (AsistenciasScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Inicio Profesor (ProfessorDashboard) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Inicio Tutor (TutorScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Asistencia por materia (AsistenciaMateriaScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Justificantes Alumno (JustificantesAlumnoScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Justificantes Tutor (JustificantesTutorScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Justificantes Profesor (JustificantesProfesorScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Alumno: pestaña Asistencia | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Alumno: pestaña Justificantes | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Alumno: pestaña Avisos | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Alumno: pestaña Más | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Alumno: Nuevo justificante (CrearJustificanteScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Alumno: Kárdex (KardexAlumnoScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Alumno: Psicología mis citas (CitasAlumnoScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Alumno: Noticias (NoticiasFeedScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Alumno: Mis registros (EntradasSalidasScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Alumno: Perfil (ProfileScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Alumno: Avisos pantalla completa (NotificacionesScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Profesor: pestaña Clases | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Profesor: pestaña Justificantes | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Profesor: pestaña Avisos | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Profesor: pestaña Más | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Profesor: Grupos de la materia (GruposScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Profesor: panel de clase, pestaña Asistencia | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Profesor: panel de clase, pestaña Temas | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Profesor: panel de clase, pestaña Calificaciones | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Profesor: panel de clase, pestaña Alumnos | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Profesor: panel de clase, pestaña Justificantes | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Profesor: Mis avisos pantalla completa (AvisosProfesorScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Profesor: Crear aviso (CrearAnuncioScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Profesor: Solicitar salón (PedirSalonScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Profesor: Detalle de asistencia de un alumno | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Profesor: Predicción de un alumno (PrediccionAlumnoScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Tutor: Alumnos en riesgo (AlumnosRiesgoScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Tutor: pestaña Grupos | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Tutor: pestaña Justificantes | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Tutor: pestaña Más | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Tutor: Materias del grupo (MateriasScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Tutor: Ficha del alumno en solo lectura | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Psicólogo: Agenda (PsicologoDashboardScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Alumno: Psicología agendar cita (AgendarCitaScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Alumno: Detalle de aviso (AnuncioDetalleScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Profesor: Calificaciones de la clase (CalificacionesClaseScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Profesor: Temas por fecha (TemasClaseScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Profesor: Alumnos de la materia (AlumnosMateriaScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| QR del alumno (QRScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |

## Hallazgos únicos por pantalla (peor caso)

### Inicio Alumno (AsistenciasScreen) (rol: alumno)

Sin desbordes en 15 combinaciones.

### Inicio Profesor (ProfessorDashboard) (rol: profesor)

Sin desbordes en 15 combinaciones.

### Inicio Tutor (TutorScreen) (rol: tutor)

Sin desbordes en 15 combinaciones.

### Asistencia por materia (AsistenciaMateriaScreen) (rol: alumno)

Sin desbordes en 15 combinaciones.

### Tabla de asistencias Profesor (AsistenciasMateriasScreen) (rol: profesor)

Sin desbordes en 15 combinaciones.

### Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) (rol: tutor)

Sin desbordes en 15 combinaciones.

### Justificantes Alumno (JustificantesAlumnoScreen) (rol: alumno)

Sin desbordes en 15 combinaciones.

### Justificantes Tutor (JustificantesTutorScreen) (rol: tutor)

Sin desbordes en 15 combinaciones.

### Justificantes Profesor (JustificantesProfesorScreen) (rol: profesor)

Sin desbordes en 15 combinaciones.

### Alumno: pestaña Asistencia (rol: alumno)

Sin desbordes en 15 combinaciones.

### Alumno: pestaña Justificantes (rol: alumno)

Sin desbordes en 15 combinaciones.

### Alumno: pestaña Avisos (rol: alumno)

Sin desbordes en 15 combinaciones.

### Alumno: pestaña Más (rol: alumno)

Sin desbordes en 15 combinaciones.

### Alumno: Nuevo justificante (CrearJustificanteScreen) (rol: alumno)

Sin desbordes en 15 combinaciones.

### Alumno: Kárdex (KardexAlumnoScreen) (rol: alumno)

Sin desbordes en 15 combinaciones.

### Alumno: Psicología mis citas (CitasAlumnoScreen) (rol: alumno)

Sin desbordes en 15 combinaciones.

### Alumno: Noticias (NoticiasFeedScreen) (rol: alumno)

Sin desbordes en 15 combinaciones.

### Alumno: Mis registros (EntradasSalidasScreen) (rol: alumno)

Sin desbordes en 15 combinaciones.

### Alumno: Perfil (ProfileScreen) (rol: alumno)

Sin desbordes en 15 combinaciones.

### Alumno: Avisos pantalla completa (NotificacionesScreen) (rol: alumno)

Sin desbordes en 15 combinaciones.

### Profesor: pestaña Clases (rol: profesor)

Sin desbordes en 15 combinaciones.

### Profesor: pestaña Justificantes (rol: profesor)

Sin desbordes en 15 combinaciones.

### Profesor: pestaña Avisos (rol: profesor)

Sin desbordes en 15 combinaciones.

### Profesor: pestaña Más (rol: profesor)

Sin desbordes en 15 combinaciones.

### Profesor: Grupos de la materia (GruposScreen) (rol: profesor)

Sin desbordes en 15 combinaciones.

### Profesor: panel de clase, pestaña Asistencia (rol: profesor)

Sin desbordes en 15 combinaciones.

### Profesor: panel de clase, pestaña Temas (rol: profesor)

Sin desbordes en 15 combinaciones.

### Profesor: panel de clase, pestaña Calificaciones (rol: profesor)

Sin desbordes en 15 combinaciones.

### Profesor: panel de clase, pestaña Alumnos (rol: profesor)

Sin desbordes en 15 combinaciones.

### Profesor: panel de clase, pestaña Justificantes (rol: profesor)

Sin desbordes en 15 combinaciones.

### Profesor: Mis avisos pantalla completa (AvisosProfesorScreen) (rol: profesor)

Sin desbordes en 15 combinaciones.

### Profesor: Crear aviso (CrearAnuncioScreen) (rol: profesor)

Sin desbordes en 15 combinaciones.

### Profesor: Solicitar salón (PedirSalonScreen) (rol: profesor)

Sin desbordes en 15 combinaciones.

### Profesor: Detalle de asistencia de un alumno (rol: profesor)

Sin desbordes en 15 combinaciones.

### Profesor: Predicción de un alumno (PrediccionAlumnoScreen) (rol: profesor)

Sin desbordes en 15 combinaciones.

### Tutor: Alumnos en riesgo (AlumnosRiesgoScreen) (rol: tutor)

Sin desbordes en 15 combinaciones.

### Tutor: pestaña Grupos (rol: tutor)

Sin desbordes en 15 combinaciones.

### Tutor: pestaña Justificantes (rol: tutor)

Sin desbordes en 15 combinaciones.

### Tutor: pestaña Más (rol: tutor)

Sin desbordes en 15 combinaciones.

### Tutor: Materias del grupo (MateriasScreen) (rol: tutor)

Sin desbordes en 15 combinaciones.

### Tutor: Ficha del alumno en solo lectura (rol: tutor)

Sin desbordes en 15 combinaciones.

### Psicólogo: Agenda (PsicologoDashboardScreen) (rol: psicologo)

Sin desbordes en 15 combinaciones.

### Alumno: Psicología agendar cita (AgendarCitaScreen) (rol: alumno)

Sin desbordes en 15 combinaciones.

### Alumno: Detalle de aviso (AnuncioDetalleScreen) (rol: alumno)

Sin desbordes en 15 combinaciones.

### Profesor: Calificaciones de la clase (CalificacionesClaseScreen) (rol: profesor)

Sin desbordes en 15 combinaciones.

### Profesor: Temas por fecha (TemasClaseScreen) (rol: profesor)

Sin desbordes en 15 combinaciones.

### Profesor: Alumnos de la materia (AlumnosMateriaScreen) (rol: profesor)

Sin desbordes en 15 combinaciones.

### QR del alumno (QRScreen) (rol: alumno)

Sin desbordes en 15 combinaciones.

## Tabla completa pantalla x tamaño x escala

| Pantalla | Tamaño | Escala | Resultado | Detalle |
|---|---|---|---|---|
| Inicio Alumno (AsistenciasScreen) | 320x568 | 1.0 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 320x568 | 1.3 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 320x568 | 2.0 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 360x800 | 1.0 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 360x800 | 1.3 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 360x800 | 2.0 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 412x915 | 1.0 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 412x915 | 1.3 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 412x915 | 2.0 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 600x960 | 1.0 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 600x960 | 1.3 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 600x960 | 2.0 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 1024x768 | 1.0 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 1024x768 | 1.3 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 1024x768 | 2.0 | OK |  |
| Inicio Profesor (ProfessorDashboard) | 320x568 | 1.0 | OK |  |
| Inicio Profesor (ProfessorDashboard) | 320x568 | 1.3 | OK |  |
| Inicio Profesor (ProfessorDashboard) | 320x568 | 2.0 | OK |  |
| Inicio Profesor (ProfessorDashboard) | 360x800 | 1.0 | OK |  |
| Inicio Profesor (ProfessorDashboard) | 360x800 | 1.3 | OK |  |
| Inicio Profesor (ProfessorDashboard) | 360x800 | 2.0 | OK |  |
| Inicio Profesor (ProfessorDashboard) | 412x915 | 1.0 | OK |  |
| Inicio Profesor (ProfessorDashboard) | 412x915 | 1.3 | OK |  |
| Inicio Profesor (ProfessorDashboard) | 412x915 | 2.0 | OK |  |
| Inicio Profesor (ProfessorDashboard) | 600x960 | 1.0 | OK |  |
| Inicio Profesor (ProfessorDashboard) | 600x960 | 1.3 | OK |  |
| Inicio Profesor (ProfessorDashboard) | 600x960 | 2.0 | OK |  |
| Inicio Profesor (ProfessorDashboard) | 1024x768 | 1.0 | OK |  |
| Inicio Profesor (ProfessorDashboard) | 1024x768 | 1.3 | OK |  |
| Inicio Profesor (ProfessorDashboard) | 1024x768 | 2.0 | OK |  |
| Inicio Tutor (TutorScreen) | 320x568 | 1.0 | OK |  |
| Inicio Tutor (TutorScreen) | 320x568 | 1.3 | OK |  |
| Inicio Tutor (TutorScreen) | 320x568 | 2.0 | OK |  |
| Inicio Tutor (TutorScreen) | 360x800 | 1.0 | OK |  |
| Inicio Tutor (TutorScreen) | 360x800 | 1.3 | OK |  |
| Inicio Tutor (TutorScreen) | 360x800 | 2.0 | OK |  |
| Inicio Tutor (TutorScreen) | 412x915 | 1.0 | OK |  |
| Inicio Tutor (TutorScreen) | 412x915 | 1.3 | OK |  |
| Inicio Tutor (TutorScreen) | 412x915 | 2.0 | OK |  |
| Inicio Tutor (TutorScreen) | 600x960 | 1.0 | OK |  |
| Inicio Tutor (TutorScreen) | 600x960 | 1.3 | OK |  |
| Inicio Tutor (TutorScreen) | 600x960 | 2.0 | OK |  |
| Inicio Tutor (TutorScreen) | 1024x768 | 1.0 | OK |  |
| Inicio Tutor (TutorScreen) | 1024x768 | 1.3 | OK |  |
| Inicio Tutor (TutorScreen) | 1024x768 | 2.0 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 320x568 | 1.0 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 320x568 | 1.3 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 320x568 | 2.0 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 360x800 | 1.0 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 360x800 | 1.3 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 360x800 | 2.0 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 412x915 | 1.0 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 412x915 | 1.3 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 412x915 | 2.0 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 600x960 | 1.0 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 600x960 | 1.3 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 600x960 | 2.0 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 1024x768 | 1.0 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 1024x768 | 1.3 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 1024x768 | 2.0 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 320x568 | 1.0 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 320x568 | 1.3 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 320x568 | 2.0 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 360x800 | 1.0 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 360x800 | 1.3 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 360x800 | 2.0 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 412x915 | 1.0 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 412x915 | 1.3 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 412x915 | 2.0 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 600x960 | 1.0 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 600x960 | 1.3 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 600x960 | 2.0 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 1024x768 | 1.0 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 1024x768 | 1.3 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 1024x768 | 2.0 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 320x568 | 1.0 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 320x568 | 1.3 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 320x568 | 2.0 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 360x800 | 1.0 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 360x800 | 1.3 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 360x800 | 2.0 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 412x915 | 1.0 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 412x915 | 1.3 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 412x915 | 2.0 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 600x960 | 1.0 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 600x960 | 1.3 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 600x960 | 2.0 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 1024x768 | 1.0 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 1024x768 | 1.3 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 1024x768 | 2.0 | OK |  |
| Justificantes Alumno (JustificantesAlumnoScreen) | 320x568 | 1.0 | OK |  |
| Justificantes Alumno (JustificantesAlumnoScreen) | 320x568 | 1.3 | OK |  |
| Justificantes Alumno (JustificantesAlumnoScreen) | 320x568 | 2.0 | OK |  |
| Justificantes Alumno (JustificantesAlumnoScreen) | 360x800 | 1.0 | OK |  |
| Justificantes Alumno (JustificantesAlumnoScreen) | 360x800 | 1.3 | OK |  |
| Justificantes Alumno (JustificantesAlumnoScreen) | 360x800 | 2.0 | OK |  |
| Justificantes Alumno (JustificantesAlumnoScreen) | 412x915 | 1.0 | OK |  |
| Justificantes Alumno (JustificantesAlumnoScreen) | 412x915 | 1.3 | OK |  |
| Justificantes Alumno (JustificantesAlumnoScreen) | 412x915 | 2.0 | OK |  |
| Justificantes Alumno (JustificantesAlumnoScreen) | 600x960 | 1.0 | OK |  |
| Justificantes Alumno (JustificantesAlumnoScreen) | 600x960 | 1.3 | OK |  |
| Justificantes Alumno (JustificantesAlumnoScreen) | 600x960 | 2.0 | OK |  |
| Justificantes Alumno (JustificantesAlumnoScreen) | 1024x768 | 1.0 | OK |  |
| Justificantes Alumno (JustificantesAlumnoScreen) | 1024x768 | 1.3 | OK |  |
| Justificantes Alumno (JustificantesAlumnoScreen) | 1024x768 | 2.0 | OK |  |
| Justificantes Tutor (JustificantesTutorScreen) | 320x568 | 1.0 | OK |  |
| Justificantes Tutor (JustificantesTutorScreen) | 320x568 | 1.3 | OK |  |
| Justificantes Tutor (JustificantesTutorScreen) | 320x568 | 2.0 | OK |  |
| Justificantes Tutor (JustificantesTutorScreen) | 360x800 | 1.0 | OK |  |
| Justificantes Tutor (JustificantesTutorScreen) | 360x800 | 1.3 | OK |  |
| Justificantes Tutor (JustificantesTutorScreen) | 360x800 | 2.0 | OK |  |
| Justificantes Tutor (JustificantesTutorScreen) | 412x915 | 1.0 | OK |  |
| Justificantes Tutor (JustificantesTutorScreen) | 412x915 | 1.3 | OK |  |
| Justificantes Tutor (JustificantesTutorScreen) | 412x915 | 2.0 | OK |  |
| Justificantes Tutor (JustificantesTutorScreen) | 600x960 | 1.0 | OK |  |
| Justificantes Tutor (JustificantesTutorScreen) | 600x960 | 1.3 | OK |  |
| Justificantes Tutor (JustificantesTutorScreen) | 600x960 | 2.0 | OK |  |
| Justificantes Tutor (JustificantesTutorScreen) | 1024x768 | 1.0 | OK |  |
| Justificantes Tutor (JustificantesTutorScreen) | 1024x768 | 1.3 | OK |  |
| Justificantes Tutor (JustificantesTutorScreen) | 1024x768 | 2.0 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 320x568 | 1.0 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 320x568 | 1.3 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 320x568 | 2.0 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 360x800 | 1.0 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 360x800 | 1.3 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 360x800 | 2.0 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 412x915 | 1.0 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 412x915 | 1.3 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 412x915 | 2.0 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 600x960 | 1.0 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 600x960 | 1.3 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 600x960 | 2.0 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 1024x768 | 1.0 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 1024x768 | 1.3 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 1024x768 | 2.0 | OK |  |
| Alumno: pestaña Asistencia | 320x568 | 1.0 | OK |  |
| Alumno: pestaña Asistencia | 320x568 | 1.3 | OK |  |
| Alumno: pestaña Asistencia | 320x568 | 2.0 | OK |  |
| Alumno: pestaña Asistencia | 360x800 | 1.0 | OK |  |
| Alumno: pestaña Asistencia | 360x800 | 1.3 | OK |  |
| Alumno: pestaña Asistencia | 360x800 | 2.0 | OK |  |
| Alumno: pestaña Asistencia | 412x915 | 1.0 | OK |  |
| Alumno: pestaña Asistencia | 412x915 | 1.3 | OK |  |
| Alumno: pestaña Asistencia | 412x915 | 2.0 | OK |  |
| Alumno: pestaña Asistencia | 600x960 | 1.0 | OK |  |
| Alumno: pestaña Asistencia | 600x960 | 1.3 | OK |  |
| Alumno: pestaña Asistencia | 600x960 | 2.0 | OK |  |
| Alumno: pestaña Asistencia | 1024x768 | 1.0 | OK |  |
| Alumno: pestaña Asistencia | 1024x768 | 1.3 | OK |  |
| Alumno: pestaña Asistencia | 1024x768 | 2.0 | OK |  |
| Alumno: pestaña Justificantes | 320x568 | 1.0 | OK |  |
| Alumno: pestaña Justificantes | 320x568 | 1.3 | OK |  |
| Alumno: pestaña Justificantes | 320x568 | 2.0 | OK |  |
| Alumno: pestaña Justificantes | 360x800 | 1.0 | OK |  |
| Alumno: pestaña Justificantes | 360x800 | 1.3 | OK |  |
| Alumno: pestaña Justificantes | 360x800 | 2.0 | OK |  |
| Alumno: pestaña Justificantes | 412x915 | 1.0 | OK |  |
| Alumno: pestaña Justificantes | 412x915 | 1.3 | OK |  |
| Alumno: pestaña Justificantes | 412x915 | 2.0 | OK |  |
| Alumno: pestaña Justificantes | 600x960 | 1.0 | OK |  |
| Alumno: pestaña Justificantes | 600x960 | 1.3 | OK |  |
| Alumno: pestaña Justificantes | 600x960 | 2.0 | OK |  |
| Alumno: pestaña Justificantes | 1024x768 | 1.0 | OK |  |
| Alumno: pestaña Justificantes | 1024x768 | 1.3 | OK |  |
| Alumno: pestaña Justificantes | 1024x768 | 2.0 | OK |  |
| Alumno: pestaña Avisos | 320x568 | 1.0 | OK |  |
| Alumno: pestaña Avisos | 320x568 | 1.3 | OK |  |
| Alumno: pestaña Avisos | 320x568 | 2.0 | OK |  |
| Alumno: pestaña Avisos | 360x800 | 1.0 | OK |  |
| Alumno: pestaña Avisos | 360x800 | 1.3 | OK |  |
| Alumno: pestaña Avisos | 360x800 | 2.0 | OK |  |
| Alumno: pestaña Avisos | 412x915 | 1.0 | OK |  |
| Alumno: pestaña Avisos | 412x915 | 1.3 | OK |  |
| Alumno: pestaña Avisos | 412x915 | 2.0 | OK |  |
| Alumno: pestaña Avisos | 600x960 | 1.0 | OK |  |
| Alumno: pestaña Avisos | 600x960 | 1.3 | OK |  |
| Alumno: pestaña Avisos | 600x960 | 2.0 | OK |  |
| Alumno: pestaña Avisos | 1024x768 | 1.0 | OK |  |
| Alumno: pestaña Avisos | 1024x768 | 1.3 | OK |  |
| Alumno: pestaña Avisos | 1024x768 | 2.0 | OK |  |
| Alumno: pestaña Más | 320x568 | 1.0 | OK |  |
| Alumno: pestaña Más | 320x568 | 1.3 | OK |  |
| Alumno: pestaña Más | 320x568 | 2.0 | OK |  |
| Alumno: pestaña Más | 360x800 | 1.0 | OK |  |
| Alumno: pestaña Más | 360x800 | 1.3 | OK |  |
| Alumno: pestaña Más | 360x800 | 2.0 | OK |  |
| Alumno: pestaña Más | 412x915 | 1.0 | OK |  |
| Alumno: pestaña Más | 412x915 | 1.3 | OK |  |
| Alumno: pestaña Más | 412x915 | 2.0 | OK |  |
| Alumno: pestaña Más | 600x960 | 1.0 | OK |  |
| Alumno: pestaña Más | 600x960 | 1.3 | OK |  |
| Alumno: pestaña Más | 600x960 | 2.0 | OK |  |
| Alumno: pestaña Más | 1024x768 | 1.0 | OK |  |
| Alumno: pestaña Más | 1024x768 | 1.3 | OK |  |
| Alumno: pestaña Más | 1024x768 | 2.0 | OK |  |
| Alumno: Nuevo justificante (CrearJustificanteScreen) | 320x568 | 1.0 | OK |  |
| Alumno: Nuevo justificante (CrearJustificanteScreen) | 320x568 | 1.3 | OK |  |
| Alumno: Nuevo justificante (CrearJustificanteScreen) | 320x568 | 2.0 | OK |  |
| Alumno: Nuevo justificante (CrearJustificanteScreen) | 360x800 | 1.0 | OK |  |
| Alumno: Nuevo justificante (CrearJustificanteScreen) | 360x800 | 1.3 | OK |  |
| Alumno: Nuevo justificante (CrearJustificanteScreen) | 360x800 | 2.0 | OK |  |
| Alumno: Nuevo justificante (CrearJustificanteScreen) | 412x915 | 1.0 | OK |  |
| Alumno: Nuevo justificante (CrearJustificanteScreen) | 412x915 | 1.3 | OK |  |
| Alumno: Nuevo justificante (CrearJustificanteScreen) | 412x915 | 2.0 | OK |  |
| Alumno: Nuevo justificante (CrearJustificanteScreen) | 600x960 | 1.0 | OK |  |
| Alumno: Nuevo justificante (CrearJustificanteScreen) | 600x960 | 1.3 | OK |  |
| Alumno: Nuevo justificante (CrearJustificanteScreen) | 600x960 | 2.0 | OK |  |
| Alumno: Nuevo justificante (CrearJustificanteScreen) | 1024x768 | 1.0 | OK |  |
| Alumno: Nuevo justificante (CrearJustificanteScreen) | 1024x768 | 1.3 | OK |  |
| Alumno: Nuevo justificante (CrearJustificanteScreen) | 1024x768 | 2.0 | OK |  |
| Alumno: Kárdex (KardexAlumnoScreen) | 320x568 | 1.0 | OK |  |
| Alumno: Kárdex (KardexAlumnoScreen) | 320x568 | 1.3 | OK |  |
| Alumno: Kárdex (KardexAlumnoScreen) | 320x568 | 2.0 | OK |  |
| Alumno: Kárdex (KardexAlumnoScreen) | 360x800 | 1.0 | OK |  |
| Alumno: Kárdex (KardexAlumnoScreen) | 360x800 | 1.3 | OK |  |
| Alumno: Kárdex (KardexAlumnoScreen) | 360x800 | 2.0 | OK |  |
| Alumno: Kárdex (KardexAlumnoScreen) | 412x915 | 1.0 | OK |  |
| Alumno: Kárdex (KardexAlumnoScreen) | 412x915 | 1.3 | OK |  |
| Alumno: Kárdex (KardexAlumnoScreen) | 412x915 | 2.0 | OK |  |
| Alumno: Kárdex (KardexAlumnoScreen) | 600x960 | 1.0 | OK |  |
| Alumno: Kárdex (KardexAlumnoScreen) | 600x960 | 1.3 | OK |  |
| Alumno: Kárdex (KardexAlumnoScreen) | 600x960 | 2.0 | OK |  |
| Alumno: Kárdex (KardexAlumnoScreen) | 1024x768 | 1.0 | OK |  |
| Alumno: Kárdex (KardexAlumnoScreen) | 1024x768 | 1.3 | OK |  |
| Alumno: Kárdex (KardexAlumnoScreen) | 1024x768 | 2.0 | OK |  |
| Alumno: Psicología mis citas (CitasAlumnoScreen) | 320x568 | 1.0 | OK |  |
| Alumno: Psicología mis citas (CitasAlumnoScreen) | 320x568 | 1.3 | OK |  |
| Alumno: Psicología mis citas (CitasAlumnoScreen) | 320x568 | 2.0 | OK |  |
| Alumno: Psicología mis citas (CitasAlumnoScreen) | 360x800 | 1.0 | OK |  |
| Alumno: Psicología mis citas (CitasAlumnoScreen) | 360x800 | 1.3 | OK |  |
| Alumno: Psicología mis citas (CitasAlumnoScreen) | 360x800 | 2.0 | OK |  |
| Alumno: Psicología mis citas (CitasAlumnoScreen) | 412x915 | 1.0 | OK |  |
| Alumno: Psicología mis citas (CitasAlumnoScreen) | 412x915 | 1.3 | OK |  |
| Alumno: Psicología mis citas (CitasAlumnoScreen) | 412x915 | 2.0 | OK |  |
| Alumno: Psicología mis citas (CitasAlumnoScreen) | 600x960 | 1.0 | OK |  |
| Alumno: Psicología mis citas (CitasAlumnoScreen) | 600x960 | 1.3 | OK |  |
| Alumno: Psicología mis citas (CitasAlumnoScreen) | 600x960 | 2.0 | OK |  |
| Alumno: Psicología mis citas (CitasAlumnoScreen) | 1024x768 | 1.0 | OK |  |
| Alumno: Psicología mis citas (CitasAlumnoScreen) | 1024x768 | 1.3 | OK |  |
| Alumno: Psicología mis citas (CitasAlumnoScreen) | 1024x768 | 2.0 | OK |  |
| Alumno: Noticias (NoticiasFeedScreen) | 320x568 | 1.0 | OK |  |
| Alumno: Noticias (NoticiasFeedScreen) | 320x568 | 1.3 | OK |  |
| Alumno: Noticias (NoticiasFeedScreen) | 320x568 | 2.0 | OK |  |
| Alumno: Noticias (NoticiasFeedScreen) | 360x800 | 1.0 | OK |  |
| Alumno: Noticias (NoticiasFeedScreen) | 360x800 | 1.3 | OK |  |
| Alumno: Noticias (NoticiasFeedScreen) | 360x800 | 2.0 | OK |  |
| Alumno: Noticias (NoticiasFeedScreen) | 412x915 | 1.0 | OK |  |
| Alumno: Noticias (NoticiasFeedScreen) | 412x915 | 1.3 | OK |  |
| Alumno: Noticias (NoticiasFeedScreen) | 412x915 | 2.0 | OK |  |
| Alumno: Noticias (NoticiasFeedScreen) | 600x960 | 1.0 | OK |  |
| Alumno: Noticias (NoticiasFeedScreen) | 600x960 | 1.3 | OK |  |
| Alumno: Noticias (NoticiasFeedScreen) | 600x960 | 2.0 | OK |  |
| Alumno: Noticias (NoticiasFeedScreen) | 1024x768 | 1.0 | OK |  |
| Alumno: Noticias (NoticiasFeedScreen) | 1024x768 | 1.3 | OK |  |
| Alumno: Noticias (NoticiasFeedScreen) | 1024x768 | 2.0 | OK |  |
| Alumno: Mis registros (EntradasSalidasScreen) | 320x568 | 1.0 | OK |  |
| Alumno: Mis registros (EntradasSalidasScreen) | 320x568 | 1.3 | OK |  |
| Alumno: Mis registros (EntradasSalidasScreen) | 320x568 | 2.0 | OK |  |
| Alumno: Mis registros (EntradasSalidasScreen) | 360x800 | 1.0 | OK |  |
| Alumno: Mis registros (EntradasSalidasScreen) | 360x800 | 1.3 | OK |  |
| Alumno: Mis registros (EntradasSalidasScreen) | 360x800 | 2.0 | OK |  |
| Alumno: Mis registros (EntradasSalidasScreen) | 412x915 | 1.0 | OK |  |
| Alumno: Mis registros (EntradasSalidasScreen) | 412x915 | 1.3 | OK |  |
| Alumno: Mis registros (EntradasSalidasScreen) | 412x915 | 2.0 | OK |  |
| Alumno: Mis registros (EntradasSalidasScreen) | 600x960 | 1.0 | OK |  |
| Alumno: Mis registros (EntradasSalidasScreen) | 600x960 | 1.3 | OK |  |
| Alumno: Mis registros (EntradasSalidasScreen) | 600x960 | 2.0 | OK |  |
| Alumno: Mis registros (EntradasSalidasScreen) | 1024x768 | 1.0 | OK |  |
| Alumno: Mis registros (EntradasSalidasScreen) | 1024x768 | 1.3 | OK |  |
| Alumno: Mis registros (EntradasSalidasScreen) | 1024x768 | 2.0 | OK |  |
| Alumno: Perfil (ProfileScreen) | 320x568 | 1.0 | OK |  |
| Alumno: Perfil (ProfileScreen) | 320x568 | 1.3 | OK |  |
| Alumno: Perfil (ProfileScreen) | 320x568 | 2.0 | OK |  |
| Alumno: Perfil (ProfileScreen) | 360x800 | 1.0 | OK |  |
| Alumno: Perfil (ProfileScreen) | 360x800 | 1.3 | OK |  |
| Alumno: Perfil (ProfileScreen) | 360x800 | 2.0 | OK |  |
| Alumno: Perfil (ProfileScreen) | 412x915 | 1.0 | OK |  |
| Alumno: Perfil (ProfileScreen) | 412x915 | 1.3 | OK |  |
| Alumno: Perfil (ProfileScreen) | 412x915 | 2.0 | OK |  |
| Alumno: Perfil (ProfileScreen) | 600x960 | 1.0 | OK |  |
| Alumno: Perfil (ProfileScreen) | 600x960 | 1.3 | OK |  |
| Alumno: Perfil (ProfileScreen) | 600x960 | 2.0 | OK |  |
| Alumno: Perfil (ProfileScreen) | 1024x768 | 1.0 | OK |  |
| Alumno: Perfil (ProfileScreen) | 1024x768 | 1.3 | OK |  |
| Alumno: Perfil (ProfileScreen) | 1024x768 | 2.0 | OK |  |
| Alumno: Avisos pantalla completa (NotificacionesScreen) | 320x568 | 1.0 | OK |  |
| Alumno: Avisos pantalla completa (NotificacionesScreen) | 320x568 | 1.3 | OK |  |
| Alumno: Avisos pantalla completa (NotificacionesScreen) | 320x568 | 2.0 | OK |  |
| Alumno: Avisos pantalla completa (NotificacionesScreen) | 360x800 | 1.0 | OK |  |
| Alumno: Avisos pantalla completa (NotificacionesScreen) | 360x800 | 1.3 | OK |  |
| Alumno: Avisos pantalla completa (NotificacionesScreen) | 360x800 | 2.0 | OK |  |
| Alumno: Avisos pantalla completa (NotificacionesScreen) | 412x915 | 1.0 | OK |  |
| Alumno: Avisos pantalla completa (NotificacionesScreen) | 412x915 | 1.3 | OK |  |
| Alumno: Avisos pantalla completa (NotificacionesScreen) | 412x915 | 2.0 | OK |  |
| Alumno: Avisos pantalla completa (NotificacionesScreen) | 600x960 | 1.0 | OK |  |
| Alumno: Avisos pantalla completa (NotificacionesScreen) | 600x960 | 1.3 | OK |  |
| Alumno: Avisos pantalla completa (NotificacionesScreen) | 600x960 | 2.0 | OK |  |
| Alumno: Avisos pantalla completa (NotificacionesScreen) | 1024x768 | 1.0 | OK |  |
| Alumno: Avisos pantalla completa (NotificacionesScreen) | 1024x768 | 1.3 | OK |  |
| Alumno: Avisos pantalla completa (NotificacionesScreen) | 1024x768 | 2.0 | OK |  |
| Profesor: pestaña Clases | 320x568 | 1.0 | OK |  |
| Profesor: pestaña Clases | 320x568 | 1.3 | OK |  |
| Profesor: pestaña Clases | 320x568 | 2.0 | OK |  |
| Profesor: pestaña Clases | 360x800 | 1.0 | OK |  |
| Profesor: pestaña Clases | 360x800 | 1.3 | OK |  |
| Profesor: pestaña Clases | 360x800 | 2.0 | OK |  |
| Profesor: pestaña Clases | 412x915 | 1.0 | OK |  |
| Profesor: pestaña Clases | 412x915 | 1.3 | OK |  |
| Profesor: pestaña Clases | 412x915 | 2.0 | OK |  |
| Profesor: pestaña Clases | 600x960 | 1.0 | OK |  |
| Profesor: pestaña Clases | 600x960 | 1.3 | OK |  |
| Profesor: pestaña Clases | 600x960 | 2.0 | OK |  |
| Profesor: pestaña Clases | 1024x768 | 1.0 | OK |  |
| Profesor: pestaña Clases | 1024x768 | 1.3 | OK |  |
| Profesor: pestaña Clases | 1024x768 | 2.0 | OK |  |
| Profesor: pestaña Justificantes | 320x568 | 1.0 | OK |  |
| Profesor: pestaña Justificantes | 320x568 | 1.3 | OK |  |
| Profesor: pestaña Justificantes | 320x568 | 2.0 | OK |  |
| Profesor: pestaña Justificantes | 360x800 | 1.0 | OK |  |
| Profesor: pestaña Justificantes | 360x800 | 1.3 | OK |  |
| Profesor: pestaña Justificantes | 360x800 | 2.0 | OK |  |
| Profesor: pestaña Justificantes | 412x915 | 1.0 | OK |  |
| Profesor: pestaña Justificantes | 412x915 | 1.3 | OK |  |
| Profesor: pestaña Justificantes | 412x915 | 2.0 | OK |  |
| Profesor: pestaña Justificantes | 600x960 | 1.0 | OK |  |
| Profesor: pestaña Justificantes | 600x960 | 1.3 | OK |  |
| Profesor: pestaña Justificantes | 600x960 | 2.0 | OK |  |
| Profesor: pestaña Justificantes | 1024x768 | 1.0 | OK |  |
| Profesor: pestaña Justificantes | 1024x768 | 1.3 | OK |  |
| Profesor: pestaña Justificantes | 1024x768 | 2.0 | OK |  |
| Profesor: pestaña Avisos | 320x568 | 1.0 | OK |  |
| Profesor: pestaña Avisos | 320x568 | 1.3 | OK |  |
| Profesor: pestaña Avisos | 320x568 | 2.0 | OK |  |
| Profesor: pestaña Avisos | 360x800 | 1.0 | OK |  |
| Profesor: pestaña Avisos | 360x800 | 1.3 | OK |  |
| Profesor: pestaña Avisos | 360x800 | 2.0 | OK |  |
| Profesor: pestaña Avisos | 412x915 | 1.0 | OK |  |
| Profesor: pestaña Avisos | 412x915 | 1.3 | OK |  |
| Profesor: pestaña Avisos | 412x915 | 2.0 | OK |  |
| Profesor: pestaña Avisos | 600x960 | 1.0 | OK |  |
| Profesor: pestaña Avisos | 600x960 | 1.3 | OK |  |
| Profesor: pestaña Avisos | 600x960 | 2.0 | OK |  |
| Profesor: pestaña Avisos | 1024x768 | 1.0 | OK |  |
| Profesor: pestaña Avisos | 1024x768 | 1.3 | OK |  |
| Profesor: pestaña Avisos | 1024x768 | 2.0 | OK |  |
| Profesor: pestaña Más | 320x568 | 1.0 | OK |  |
| Profesor: pestaña Más | 320x568 | 1.3 | OK |  |
| Profesor: pestaña Más | 320x568 | 2.0 | OK |  |
| Profesor: pestaña Más | 360x800 | 1.0 | OK |  |
| Profesor: pestaña Más | 360x800 | 1.3 | OK |  |
| Profesor: pestaña Más | 360x800 | 2.0 | OK |  |
| Profesor: pestaña Más | 412x915 | 1.0 | OK |  |
| Profesor: pestaña Más | 412x915 | 1.3 | OK |  |
| Profesor: pestaña Más | 412x915 | 2.0 | OK |  |
| Profesor: pestaña Más | 600x960 | 1.0 | OK |  |
| Profesor: pestaña Más | 600x960 | 1.3 | OK |  |
| Profesor: pestaña Más | 600x960 | 2.0 | OK |  |
| Profesor: pestaña Más | 1024x768 | 1.0 | OK |  |
| Profesor: pestaña Más | 1024x768 | 1.3 | OK |  |
| Profesor: pestaña Más | 1024x768 | 2.0 | OK |  |
| Profesor: Grupos de la materia (GruposScreen) | 320x568 | 1.0 | OK |  |
| Profesor: Grupos de la materia (GruposScreen) | 320x568 | 1.3 | OK |  |
| Profesor: Grupos de la materia (GruposScreen) | 320x568 | 2.0 | OK |  |
| Profesor: Grupos de la materia (GruposScreen) | 360x800 | 1.0 | OK |  |
| Profesor: Grupos de la materia (GruposScreen) | 360x800 | 1.3 | OK |  |
| Profesor: Grupos de la materia (GruposScreen) | 360x800 | 2.0 | OK |  |
| Profesor: Grupos de la materia (GruposScreen) | 412x915 | 1.0 | OK |  |
| Profesor: Grupos de la materia (GruposScreen) | 412x915 | 1.3 | OK |  |
| Profesor: Grupos de la materia (GruposScreen) | 412x915 | 2.0 | OK |  |
| Profesor: Grupos de la materia (GruposScreen) | 600x960 | 1.0 | OK |  |
| Profesor: Grupos de la materia (GruposScreen) | 600x960 | 1.3 | OK |  |
| Profesor: Grupos de la materia (GruposScreen) | 600x960 | 2.0 | OK |  |
| Profesor: Grupos de la materia (GruposScreen) | 1024x768 | 1.0 | OK |  |
| Profesor: Grupos de la materia (GruposScreen) | 1024x768 | 1.3 | OK |  |
| Profesor: Grupos de la materia (GruposScreen) | 1024x768 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Asistencia | 320x568 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Asistencia | 320x568 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Asistencia | 320x568 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Asistencia | 360x800 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Asistencia | 360x800 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Asistencia | 360x800 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Asistencia | 412x915 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Asistencia | 412x915 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Asistencia | 412x915 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Asistencia | 600x960 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Asistencia | 600x960 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Asistencia | 600x960 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Asistencia | 1024x768 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Asistencia | 1024x768 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Asistencia | 1024x768 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Temas | 320x568 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Temas | 320x568 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Temas | 320x568 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Temas | 360x800 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Temas | 360x800 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Temas | 360x800 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Temas | 412x915 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Temas | 412x915 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Temas | 412x915 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Temas | 600x960 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Temas | 600x960 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Temas | 600x960 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Temas | 1024x768 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Temas | 1024x768 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Temas | 1024x768 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Calificaciones | 320x568 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Calificaciones | 320x568 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Calificaciones | 320x568 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Calificaciones | 360x800 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Calificaciones | 360x800 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Calificaciones | 360x800 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Calificaciones | 412x915 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Calificaciones | 412x915 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Calificaciones | 412x915 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Calificaciones | 600x960 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Calificaciones | 600x960 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Calificaciones | 600x960 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Calificaciones | 1024x768 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Calificaciones | 1024x768 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Calificaciones | 1024x768 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Alumnos | 320x568 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Alumnos | 320x568 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Alumnos | 320x568 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Alumnos | 360x800 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Alumnos | 360x800 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Alumnos | 360x800 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Alumnos | 412x915 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Alumnos | 412x915 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Alumnos | 412x915 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Alumnos | 600x960 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Alumnos | 600x960 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Alumnos | 600x960 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Alumnos | 1024x768 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Alumnos | 1024x768 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Alumnos | 1024x768 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Justificantes | 320x568 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Justificantes | 320x568 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Justificantes | 320x568 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Justificantes | 360x800 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Justificantes | 360x800 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Justificantes | 360x800 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Justificantes | 412x915 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Justificantes | 412x915 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Justificantes | 412x915 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Justificantes | 600x960 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Justificantes | 600x960 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Justificantes | 600x960 | 2.0 | OK |  |
| Profesor: panel de clase, pestaña Justificantes | 1024x768 | 1.0 | OK |  |
| Profesor: panel de clase, pestaña Justificantes | 1024x768 | 1.3 | OK |  |
| Profesor: panel de clase, pestaña Justificantes | 1024x768 | 2.0 | OK |  |
| Profesor: Mis avisos pantalla completa (AvisosProfesorScreen) | 320x568 | 1.0 | OK |  |
| Profesor: Mis avisos pantalla completa (AvisosProfesorScreen) | 320x568 | 1.3 | OK |  |
| Profesor: Mis avisos pantalla completa (AvisosProfesorScreen) | 320x568 | 2.0 | OK |  |
| Profesor: Mis avisos pantalla completa (AvisosProfesorScreen) | 360x800 | 1.0 | OK |  |
| Profesor: Mis avisos pantalla completa (AvisosProfesorScreen) | 360x800 | 1.3 | OK |  |
| Profesor: Mis avisos pantalla completa (AvisosProfesorScreen) | 360x800 | 2.0 | OK |  |
| Profesor: Mis avisos pantalla completa (AvisosProfesorScreen) | 412x915 | 1.0 | OK |  |
| Profesor: Mis avisos pantalla completa (AvisosProfesorScreen) | 412x915 | 1.3 | OK |  |
| Profesor: Mis avisos pantalla completa (AvisosProfesorScreen) | 412x915 | 2.0 | OK |  |
| Profesor: Mis avisos pantalla completa (AvisosProfesorScreen) | 600x960 | 1.0 | OK |  |
| Profesor: Mis avisos pantalla completa (AvisosProfesorScreen) | 600x960 | 1.3 | OK |  |
| Profesor: Mis avisos pantalla completa (AvisosProfesorScreen) | 600x960 | 2.0 | OK |  |
| Profesor: Mis avisos pantalla completa (AvisosProfesorScreen) | 1024x768 | 1.0 | OK |  |
| Profesor: Mis avisos pantalla completa (AvisosProfesorScreen) | 1024x768 | 1.3 | OK |  |
| Profesor: Mis avisos pantalla completa (AvisosProfesorScreen) | 1024x768 | 2.0 | OK |  |
| Profesor: Crear aviso (CrearAnuncioScreen) | 320x568 | 1.0 | OK |  |
| Profesor: Crear aviso (CrearAnuncioScreen) | 320x568 | 1.3 | OK |  |
| Profesor: Crear aviso (CrearAnuncioScreen) | 320x568 | 2.0 | OK |  |
| Profesor: Crear aviso (CrearAnuncioScreen) | 360x800 | 1.0 | OK |  |
| Profesor: Crear aviso (CrearAnuncioScreen) | 360x800 | 1.3 | OK |  |
| Profesor: Crear aviso (CrearAnuncioScreen) | 360x800 | 2.0 | OK |  |
| Profesor: Crear aviso (CrearAnuncioScreen) | 412x915 | 1.0 | OK |  |
| Profesor: Crear aviso (CrearAnuncioScreen) | 412x915 | 1.3 | OK |  |
| Profesor: Crear aviso (CrearAnuncioScreen) | 412x915 | 2.0 | OK |  |
| Profesor: Crear aviso (CrearAnuncioScreen) | 600x960 | 1.0 | OK |  |
| Profesor: Crear aviso (CrearAnuncioScreen) | 600x960 | 1.3 | OK |  |
| Profesor: Crear aviso (CrearAnuncioScreen) | 600x960 | 2.0 | OK |  |
| Profesor: Crear aviso (CrearAnuncioScreen) | 1024x768 | 1.0 | OK |  |
| Profesor: Crear aviso (CrearAnuncioScreen) | 1024x768 | 1.3 | OK |  |
| Profesor: Crear aviso (CrearAnuncioScreen) | 1024x768 | 2.0 | OK |  |
| Profesor: Solicitar salón (PedirSalonScreen) | 320x568 | 1.0 | OK |  |
| Profesor: Solicitar salón (PedirSalonScreen) | 320x568 | 1.3 | OK |  |
| Profesor: Solicitar salón (PedirSalonScreen) | 320x568 | 2.0 | OK |  |
| Profesor: Solicitar salón (PedirSalonScreen) | 360x800 | 1.0 | OK |  |
| Profesor: Solicitar salón (PedirSalonScreen) | 360x800 | 1.3 | OK |  |
| Profesor: Solicitar salón (PedirSalonScreen) | 360x800 | 2.0 | OK |  |
| Profesor: Solicitar salón (PedirSalonScreen) | 412x915 | 1.0 | OK |  |
| Profesor: Solicitar salón (PedirSalonScreen) | 412x915 | 1.3 | OK |  |
| Profesor: Solicitar salón (PedirSalonScreen) | 412x915 | 2.0 | OK |  |
| Profesor: Solicitar salón (PedirSalonScreen) | 600x960 | 1.0 | OK |  |
| Profesor: Solicitar salón (PedirSalonScreen) | 600x960 | 1.3 | OK |  |
| Profesor: Solicitar salón (PedirSalonScreen) | 600x960 | 2.0 | OK |  |
| Profesor: Solicitar salón (PedirSalonScreen) | 1024x768 | 1.0 | OK |  |
| Profesor: Solicitar salón (PedirSalonScreen) | 1024x768 | 1.3 | OK |  |
| Profesor: Solicitar salón (PedirSalonScreen) | 1024x768 | 2.0 | OK |  |
| Profesor: Detalle de asistencia de un alumno | 320x568 | 1.0 | OK |  |
| Profesor: Detalle de asistencia de un alumno | 320x568 | 1.3 | OK |  |
| Profesor: Detalle de asistencia de un alumno | 320x568 | 2.0 | OK |  |
| Profesor: Detalle de asistencia de un alumno | 360x800 | 1.0 | OK |  |
| Profesor: Detalle de asistencia de un alumno | 360x800 | 1.3 | OK |  |
| Profesor: Detalle de asistencia de un alumno | 360x800 | 2.0 | OK |  |
| Profesor: Detalle de asistencia de un alumno | 412x915 | 1.0 | OK |  |
| Profesor: Detalle de asistencia de un alumno | 412x915 | 1.3 | OK |  |
| Profesor: Detalle de asistencia de un alumno | 412x915 | 2.0 | OK |  |
| Profesor: Detalle de asistencia de un alumno | 600x960 | 1.0 | OK |  |
| Profesor: Detalle de asistencia de un alumno | 600x960 | 1.3 | OK |  |
| Profesor: Detalle de asistencia de un alumno | 600x960 | 2.0 | OK |  |
| Profesor: Detalle de asistencia de un alumno | 1024x768 | 1.0 | OK |  |
| Profesor: Detalle de asistencia de un alumno | 1024x768 | 1.3 | OK |  |
| Profesor: Detalle de asistencia de un alumno | 1024x768 | 2.0 | OK |  |
| Profesor: Predicción de un alumno (PrediccionAlumnoScreen) | 320x568 | 1.0 | OK |  |
| Profesor: Predicción de un alumno (PrediccionAlumnoScreen) | 320x568 | 1.3 | OK |  |
| Profesor: Predicción de un alumno (PrediccionAlumnoScreen) | 320x568 | 2.0 | OK |  |
| Profesor: Predicción de un alumno (PrediccionAlumnoScreen) | 360x800 | 1.0 | OK |  |
| Profesor: Predicción de un alumno (PrediccionAlumnoScreen) | 360x800 | 1.3 | OK |  |
| Profesor: Predicción de un alumno (PrediccionAlumnoScreen) | 360x800 | 2.0 | OK |  |
| Profesor: Predicción de un alumno (PrediccionAlumnoScreen) | 412x915 | 1.0 | OK |  |
| Profesor: Predicción de un alumno (PrediccionAlumnoScreen) | 412x915 | 1.3 | OK |  |
| Profesor: Predicción de un alumno (PrediccionAlumnoScreen) | 412x915 | 2.0 | OK |  |
| Profesor: Predicción de un alumno (PrediccionAlumnoScreen) | 600x960 | 1.0 | OK |  |
| Profesor: Predicción de un alumno (PrediccionAlumnoScreen) | 600x960 | 1.3 | OK |  |
| Profesor: Predicción de un alumno (PrediccionAlumnoScreen) | 600x960 | 2.0 | OK |  |
| Profesor: Predicción de un alumno (PrediccionAlumnoScreen) | 1024x768 | 1.0 | OK |  |
| Profesor: Predicción de un alumno (PrediccionAlumnoScreen) | 1024x768 | 1.3 | OK |  |
| Profesor: Predicción de un alumno (PrediccionAlumnoScreen) | 1024x768 | 2.0 | OK |  |
| Tutor: Alumnos en riesgo (AlumnosRiesgoScreen) | 320x568 | 1.0 | OK |  |
| Tutor: Alumnos en riesgo (AlumnosRiesgoScreen) | 320x568 | 1.3 | OK |  |
| Tutor: Alumnos en riesgo (AlumnosRiesgoScreen) | 320x568 | 2.0 | OK |  |
| Tutor: Alumnos en riesgo (AlumnosRiesgoScreen) | 360x800 | 1.0 | OK |  |
| Tutor: Alumnos en riesgo (AlumnosRiesgoScreen) | 360x800 | 1.3 | OK |  |
| Tutor: Alumnos en riesgo (AlumnosRiesgoScreen) | 360x800 | 2.0 | OK |  |
| Tutor: Alumnos en riesgo (AlumnosRiesgoScreen) | 412x915 | 1.0 | OK |  |
| Tutor: Alumnos en riesgo (AlumnosRiesgoScreen) | 412x915 | 1.3 | OK |  |
| Tutor: Alumnos en riesgo (AlumnosRiesgoScreen) | 412x915 | 2.0 | OK |  |
| Tutor: Alumnos en riesgo (AlumnosRiesgoScreen) | 600x960 | 1.0 | OK |  |
| Tutor: Alumnos en riesgo (AlumnosRiesgoScreen) | 600x960 | 1.3 | OK |  |
| Tutor: Alumnos en riesgo (AlumnosRiesgoScreen) | 600x960 | 2.0 | OK |  |
| Tutor: Alumnos en riesgo (AlumnosRiesgoScreen) | 1024x768 | 1.0 | OK |  |
| Tutor: Alumnos en riesgo (AlumnosRiesgoScreen) | 1024x768 | 1.3 | OK |  |
| Tutor: Alumnos en riesgo (AlumnosRiesgoScreen) | 1024x768 | 2.0 | OK |  |
| Tutor: pestaña Grupos | 320x568 | 1.0 | OK |  |
| Tutor: pestaña Grupos | 320x568 | 1.3 | OK |  |
| Tutor: pestaña Grupos | 320x568 | 2.0 | OK |  |
| Tutor: pestaña Grupos | 360x800 | 1.0 | OK |  |
| Tutor: pestaña Grupos | 360x800 | 1.3 | OK |  |
| Tutor: pestaña Grupos | 360x800 | 2.0 | OK |  |
| Tutor: pestaña Grupos | 412x915 | 1.0 | OK |  |
| Tutor: pestaña Grupos | 412x915 | 1.3 | OK |  |
| Tutor: pestaña Grupos | 412x915 | 2.0 | OK |  |
| Tutor: pestaña Grupos | 600x960 | 1.0 | OK |  |
| Tutor: pestaña Grupos | 600x960 | 1.3 | OK |  |
| Tutor: pestaña Grupos | 600x960 | 2.0 | OK |  |
| Tutor: pestaña Grupos | 1024x768 | 1.0 | OK |  |
| Tutor: pestaña Grupos | 1024x768 | 1.3 | OK |  |
| Tutor: pestaña Grupos | 1024x768 | 2.0 | OK |  |
| Tutor: pestaña Justificantes | 320x568 | 1.0 | OK |  |
| Tutor: pestaña Justificantes | 320x568 | 1.3 | OK |  |
| Tutor: pestaña Justificantes | 320x568 | 2.0 | OK |  |
| Tutor: pestaña Justificantes | 360x800 | 1.0 | OK |  |
| Tutor: pestaña Justificantes | 360x800 | 1.3 | OK |  |
| Tutor: pestaña Justificantes | 360x800 | 2.0 | OK |  |
| Tutor: pestaña Justificantes | 412x915 | 1.0 | OK |  |
| Tutor: pestaña Justificantes | 412x915 | 1.3 | OK |  |
| Tutor: pestaña Justificantes | 412x915 | 2.0 | OK |  |
| Tutor: pestaña Justificantes | 600x960 | 1.0 | OK |  |
| Tutor: pestaña Justificantes | 600x960 | 1.3 | OK |  |
| Tutor: pestaña Justificantes | 600x960 | 2.0 | OK |  |
| Tutor: pestaña Justificantes | 1024x768 | 1.0 | OK |  |
| Tutor: pestaña Justificantes | 1024x768 | 1.3 | OK |  |
| Tutor: pestaña Justificantes | 1024x768 | 2.0 | OK |  |
| Tutor: pestaña Más | 320x568 | 1.0 | OK |  |
| Tutor: pestaña Más | 320x568 | 1.3 | OK |  |
| Tutor: pestaña Más | 320x568 | 2.0 | OK |  |
| Tutor: pestaña Más | 360x800 | 1.0 | OK |  |
| Tutor: pestaña Más | 360x800 | 1.3 | OK |  |
| Tutor: pestaña Más | 360x800 | 2.0 | OK |  |
| Tutor: pestaña Más | 412x915 | 1.0 | OK |  |
| Tutor: pestaña Más | 412x915 | 1.3 | OK |  |
| Tutor: pestaña Más | 412x915 | 2.0 | OK |  |
| Tutor: pestaña Más | 600x960 | 1.0 | OK |  |
| Tutor: pestaña Más | 600x960 | 1.3 | OK |  |
| Tutor: pestaña Más | 600x960 | 2.0 | OK |  |
| Tutor: pestaña Más | 1024x768 | 1.0 | OK |  |
| Tutor: pestaña Más | 1024x768 | 1.3 | OK |  |
| Tutor: pestaña Más | 1024x768 | 2.0 | OK |  |
| Tutor: Materias del grupo (MateriasScreen) | 320x568 | 1.0 | OK |  |
| Tutor: Materias del grupo (MateriasScreen) | 320x568 | 1.3 | OK |  |
| Tutor: Materias del grupo (MateriasScreen) | 320x568 | 2.0 | OK |  |
| Tutor: Materias del grupo (MateriasScreen) | 360x800 | 1.0 | OK |  |
| Tutor: Materias del grupo (MateriasScreen) | 360x800 | 1.3 | OK |  |
| Tutor: Materias del grupo (MateriasScreen) | 360x800 | 2.0 | OK |  |
| Tutor: Materias del grupo (MateriasScreen) | 412x915 | 1.0 | OK |  |
| Tutor: Materias del grupo (MateriasScreen) | 412x915 | 1.3 | OK |  |
| Tutor: Materias del grupo (MateriasScreen) | 412x915 | 2.0 | OK |  |
| Tutor: Materias del grupo (MateriasScreen) | 600x960 | 1.0 | OK |  |
| Tutor: Materias del grupo (MateriasScreen) | 600x960 | 1.3 | OK |  |
| Tutor: Materias del grupo (MateriasScreen) | 600x960 | 2.0 | OK |  |
| Tutor: Materias del grupo (MateriasScreen) | 1024x768 | 1.0 | OK |  |
| Tutor: Materias del grupo (MateriasScreen) | 1024x768 | 1.3 | OK |  |
| Tutor: Materias del grupo (MateriasScreen) | 1024x768 | 2.0 | OK |  |
| Tutor: Ficha del alumno en solo lectura | 320x568 | 1.0 | OK |  |
| Tutor: Ficha del alumno en solo lectura | 320x568 | 1.3 | OK |  |
| Tutor: Ficha del alumno en solo lectura | 320x568 | 2.0 | OK |  |
| Tutor: Ficha del alumno en solo lectura | 360x800 | 1.0 | OK |  |
| Tutor: Ficha del alumno en solo lectura | 360x800 | 1.3 | OK |  |
| Tutor: Ficha del alumno en solo lectura | 360x800 | 2.0 | OK |  |
| Tutor: Ficha del alumno en solo lectura | 412x915 | 1.0 | OK |  |
| Tutor: Ficha del alumno en solo lectura | 412x915 | 1.3 | OK |  |
| Tutor: Ficha del alumno en solo lectura | 412x915 | 2.0 | OK |  |
| Tutor: Ficha del alumno en solo lectura | 600x960 | 1.0 | OK |  |
| Tutor: Ficha del alumno en solo lectura | 600x960 | 1.3 | OK |  |
| Tutor: Ficha del alumno en solo lectura | 600x960 | 2.0 | OK |  |
| Tutor: Ficha del alumno en solo lectura | 1024x768 | 1.0 | OK |  |
| Tutor: Ficha del alumno en solo lectura | 1024x768 | 1.3 | OK |  |
| Tutor: Ficha del alumno en solo lectura | 1024x768 | 2.0 | OK |  |
| Psicólogo: Agenda (PsicologoDashboardScreen) | 320x568 | 1.0 | OK |  |
| Psicólogo: Agenda (PsicologoDashboardScreen) | 320x568 | 1.3 | OK |  |
| Psicólogo: Agenda (PsicologoDashboardScreen) | 320x568 | 2.0 | OK |  |
| Psicólogo: Agenda (PsicologoDashboardScreen) | 360x800 | 1.0 | OK |  |
| Psicólogo: Agenda (PsicologoDashboardScreen) | 360x800 | 1.3 | OK |  |
| Psicólogo: Agenda (PsicologoDashboardScreen) | 360x800 | 2.0 | OK |  |
| Psicólogo: Agenda (PsicologoDashboardScreen) | 412x915 | 1.0 | OK |  |
| Psicólogo: Agenda (PsicologoDashboardScreen) | 412x915 | 1.3 | OK |  |
| Psicólogo: Agenda (PsicologoDashboardScreen) | 412x915 | 2.0 | OK |  |
| Psicólogo: Agenda (PsicologoDashboardScreen) | 600x960 | 1.0 | OK |  |
| Psicólogo: Agenda (PsicologoDashboardScreen) | 600x960 | 1.3 | OK |  |
| Psicólogo: Agenda (PsicologoDashboardScreen) | 600x960 | 2.0 | OK |  |
| Psicólogo: Agenda (PsicologoDashboardScreen) | 1024x768 | 1.0 | OK |  |
| Psicólogo: Agenda (PsicologoDashboardScreen) | 1024x768 | 1.3 | OK |  |
| Psicólogo: Agenda (PsicologoDashboardScreen) | 1024x768 | 2.0 | OK |  |
| Alumno: Psicología agendar cita (AgendarCitaScreen) | 320x568 | 1.0 | OK |  |
| Alumno: Psicología agendar cita (AgendarCitaScreen) | 320x568 | 1.3 | OK |  |
| Alumno: Psicología agendar cita (AgendarCitaScreen) | 320x568 | 2.0 | OK |  |
| Alumno: Psicología agendar cita (AgendarCitaScreen) | 360x800 | 1.0 | OK |  |
| Alumno: Psicología agendar cita (AgendarCitaScreen) | 360x800 | 1.3 | OK |  |
| Alumno: Psicología agendar cita (AgendarCitaScreen) | 360x800 | 2.0 | OK |  |
| Alumno: Psicología agendar cita (AgendarCitaScreen) | 412x915 | 1.0 | OK |  |
| Alumno: Psicología agendar cita (AgendarCitaScreen) | 412x915 | 1.3 | OK |  |
| Alumno: Psicología agendar cita (AgendarCitaScreen) | 412x915 | 2.0 | OK |  |
| Alumno: Psicología agendar cita (AgendarCitaScreen) | 600x960 | 1.0 | OK |  |
| Alumno: Psicología agendar cita (AgendarCitaScreen) | 600x960 | 1.3 | OK |  |
| Alumno: Psicología agendar cita (AgendarCitaScreen) | 600x960 | 2.0 | OK |  |
| Alumno: Psicología agendar cita (AgendarCitaScreen) | 1024x768 | 1.0 | OK |  |
| Alumno: Psicología agendar cita (AgendarCitaScreen) | 1024x768 | 1.3 | OK |  |
| Alumno: Psicología agendar cita (AgendarCitaScreen) | 1024x768 | 2.0 | OK |  |
| Alumno: Detalle de aviso (AnuncioDetalleScreen) | 320x568 | 1.0 | OK |  |
| Alumno: Detalle de aviso (AnuncioDetalleScreen) | 320x568 | 1.3 | OK |  |
| Alumno: Detalle de aviso (AnuncioDetalleScreen) | 320x568 | 2.0 | OK |  |
| Alumno: Detalle de aviso (AnuncioDetalleScreen) | 360x800 | 1.0 | OK |  |
| Alumno: Detalle de aviso (AnuncioDetalleScreen) | 360x800 | 1.3 | OK |  |
| Alumno: Detalle de aviso (AnuncioDetalleScreen) | 360x800 | 2.0 | OK |  |
| Alumno: Detalle de aviso (AnuncioDetalleScreen) | 412x915 | 1.0 | OK |  |
| Alumno: Detalle de aviso (AnuncioDetalleScreen) | 412x915 | 1.3 | OK |  |
| Alumno: Detalle de aviso (AnuncioDetalleScreen) | 412x915 | 2.0 | OK |  |
| Alumno: Detalle de aviso (AnuncioDetalleScreen) | 600x960 | 1.0 | OK |  |
| Alumno: Detalle de aviso (AnuncioDetalleScreen) | 600x960 | 1.3 | OK |  |
| Alumno: Detalle de aviso (AnuncioDetalleScreen) | 600x960 | 2.0 | OK |  |
| Alumno: Detalle de aviso (AnuncioDetalleScreen) | 1024x768 | 1.0 | OK |  |
| Alumno: Detalle de aviso (AnuncioDetalleScreen) | 1024x768 | 1.3 | OK |  |
| Alumno: Detalle de aviso (AnuncioDetalleScreen) | 1024x768 | 2.0 | OK |  |
| Profesor: Calificaciones de la clase (CalificacionesClaseScreen) | 320x568 | 1.0 | OK |  |
| Profesor: Calificaciones de la clase (CalificacionesClaseScreen) | 320x568 | 1.3 | OK |  |
| Profesor: Calificaciones de la clase (CalificacionesClaseScreen) | 320x568 | 2.0 | OK |  |
| Profesor: Calificaciones de la clase (CalificacionesClaseScreen) | 360x800 | 1.0 | OK |  |
| Profesor: Calificaciones de la clase (CalificacionesClaseScreen) | 360x800 | 1.3 | OK |  |
| Profesor: Calificaciones de la clase (CalificacionesClaseScreen) | 360x800 | 2.0 | OK |  |
| Profesor: Calificaciones de la clase (CalificacionesClaseScreen) | 412x915 | 1.0 | OK |  |
| Profesor: Calificaciones de la clase (CalificacionesClaseScreen) | 412x915 | 1.3 | OK |  |
| Profesor: Calificaciones de la clase (CalificacionesClaseScreen) | 412x915 | 2.0 | OK |  |
| Profesor: Calificaciones de la clase (CalificacionesClaseScreen) | 600x960 | 1.0 | OK |  |
| Profesor: Calificaciones de la clase (CalificacionesClaseScreen) | 600x960 | 1.3 | OK |  |
| Profesor: Calificaciones de la clase (CalificacionesClaseScreen) | 600x960 | 2.0 | OK |  |
| Profesor: Calificaciones de la clase (CalificacionesClaseScreen) | 1024x768 | 1.0 | OK |  |
| Profesor: Calificaciones de la clase (CalificacionesClaseScreen) | 1024x768 | 1.3 | OK |  |
| Profesor: Calificaciones de la clase (CalificacionesClaseScreen) | 1024x768 | 2.0 | OK |  |
| Profesor: Temas por fecha (TemasClaseScreen) | 320x568 | 1.0 | OK |  |
| Profesor: Temas por fecha (TemasClaseScreen) | 320x568 | 1.3 | OK |  |
| Profesor: Temas por fecha (TemasClaseScreen) | 320x568 | 2.0 | OK |  |
| Profesor: Temas por fecha (TemasClaseScreen) | 360x800 | 1.0 | OK |  |
| Profesor: Temas por fecha (TemasClaseScreen) | 360x800 | 1.3 | OK |  |
| Profesor: Temas por fecha (TemasClaseScreen) | 360x800 | 2.0 | OK |  |
| Profesor: Temas por fecha (TemasClaseScreen) | 412x915 | 1.0 | OK |  |
| Profesor: Temas por fecha (TemasClaseScreen) | 412x915 | 1.3 | OK |  |
| Profesor: Temas por fecha (TemasClaseScreen) | 412x915 | 2.0 | OK |  |
| Profesor: Temas por fecha (TemasClaseScreen) | 600x960 | 1.0 | OK |  |
| Profesor: Temas por fecha (TemasClaseScreen) | 600x960 | 1.3 | OK |  |
| Profesor: Temas por fecha (TemasClaseScreen) | 600x960 | 2.0 | OK |  |
| Profesor: Temas por fecha (TemasClaseScreen) | 1024x768 | 1.0 | OK |  |
| Profesor: Temas por fecha (TemasClaseScreen) | 1024x768 | 1.3 | OK |  |
| Profesor: Temas por fecha (TemasClaseScreen) | 1024x768 | 2.0 | OK |  |
| Profesor: Alumnos de la materia (AlumnosMateriaScreen) | 320x568 | 1.0 | OK |  |
| Profesor: Alumnos de la materia (AlumnosMateriaScreen) | 320x568 | 1.3 | OK |  |
| Profesor: Alumnos de la materia (AlumnosMateriaScreen) | 320x568 | 2.0 | OK |  |
| Profesor: Alumnos de la materia (AlumnosMateriaScreen) | 360x800 | 1.0 | OK |  |
| Profesor: Alumnos de la materia (AlumnosMateriaScreen) | 360x800 | 1.3 | OK |  |
| Profesor: Alumnos de la materia (AlumnosMateriaScreen) | 360x800 | 2.0 | OK |  |
| Profesor: Alumnos de la materia (AlumnosMateriaScreen) | 412x915 | 1.0 | OK |  |
| Profesor: Alumnos de la materia (AlumnosMateriaScreen) | 412x915 | 1.3 | OK |  |
| Profesor: Alumnos de la materia (AlumnosMateriaScreen) | 412x915 | 2.0 | OK |  |
| Profesor: Alumnos de la materia (AlumnosMateriaScreen) | 600x960 | 1.0 | OK |  |
| Profesor: Alumnos de la materia (AlumnosMateriaScreen) | 600x960 | 1.3 | OK |  |
| Profesor: Alumnos de la materia (AlumnosMateriaScreen) | 600x960 | 2.0 | OK |  |
| Profesor: Alumnos de la materia (AlumnosMateriaScreen) | 1024x768 | 1.0 | OK |  |
| Profesor: Alumnos de la materia (AlumnosMateriaScreen) | 1024x768 | 1.3 | OK |  |
| Profesor: Alumnos de la materia (AlumnosMateriaScreen) | 1024x768 | 2.0 | OK |  |
| QR del alumno (QRScreen) | 320x568 | 1.0 | OK |  |
| QR del alumno (QRScreen) | 320x568 | 1.3 | OK |  |
| QR del alumno (QRScreen) | 320x568 | 2.0 | OK |  |
| QR del alumno (QRScreen) | 360x800 | 1.0 | OK |  |
| QR del alumno (QRScreen) | 360x800 | 1.3 | OK |  |
| QR del alumno (QRScreen) | 360x800 | 2.0 | OK |  |
| QR del alumno (QRScreen) | 412x915 | 1.0 | OK |  |
| QR del alumno (QRScreen) | 412x915 | 1.3 | OK |  |
| QR del alumno (QRScreen) | 412x915 | 2.0 | OK |  |
| QR del alumno (QRScreen) | 600x960 | 1.0 | OK |  |
| QR del alumno (QRScreen) | 600x960 | 1.3 | OK |  |
| QR del alumno (QRScreen) | 600x960 | 2.0 | OK |  |
| QR del alumno (QRScreen) | 1024x768 | 1.0 | OK |  |
| QR del alumno (QRScreen) | 1024x768 | 1.3 | OK |  |
| QR del alumno (QRScreen) | 1024x768 | 2.0 | OK |  |
