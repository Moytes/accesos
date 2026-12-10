# Línea base de desbordes (Fase 0 - rediseño UI)

Generado por `test/ui/responsive_baseline_test.dart` (harness: `test/ui/responsive_harness.dart`). Documenta el estado ACTUAL, antes de rediseñar.

- Tamaños lógicos: 320x568, 360x800, 412x915, 600x960, 1024x768
- Escalas de texto: 1.0, 1.3, 2.0
- Mecanismo: `tester.view.physicalSize` (DPR 1.0) + `tester.platformDispatcher.textScaleFactorTestValue`.
- Datos: MockClient con datos de ejemplo por rol (nombres largos a propósito). Fuente de medición: Roboto (SDK) (con Ahem cada glifo mide 1 em y los desbordes se sobreestiman).

**Combinaciones: 150. Con overflow: 33. Hallazgos únicos por combinación (suma): 49.**

Para regenerar: `flutter test test/ui/responsive_baseline_test.dart`.

## Resumen (n.º de desbordes; OK = 0) por pantalla x tamaño

Cada celda: escala 1.0 / 1.3 / 2.0.

| Pantalla | 320x568 | 360x800 | 412x915 | 600x960 | 1024x768 |
|---|---|---|---|---|---|
| Inicio Alumno (AsistenciasScreen) | 1 / 3 / 3 | OK / 2 / 3 | OK / OK / 3 | OK / OK / OK | OK / OK / OK |
| Inicio Profesor (ProfessorDashboard) | OK / OK / 1 | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Inicio Tutor (TutorScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Asistencia por materia (AsistenciaMateriaScreen) | 1 / 2 / 2 | OK / 1 / 2 | OK / 1 / 2 | OK / OK / 1 | OK / OK / OK |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | OK / OK / 1 | OK / OK / 1 | OK / OK / 1 | OK / OK / 1 | OK / OK / 1 |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | OK / OK / 1 | OK / OK / 1 | OK / OK / 1 | OK / OK / 1 | OK / OK / 1 |
| Justificantes Alumno (JustificantesAlumnoScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Justificantes Tutor (JustificantesTutorScreen) | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| Justificantes Profesor (JustificantesProfesorScreen) | OK / OK / 1 | OK / OK / 1 | OK / OK / OK | OK / OK / OK | OK / OK / OK |
| QR del alumno (QRScreen) | 1 / 1 / 3 | OK / 1 / 2 | OK / OK / 1 | OK / OK / OK | OK / OK / OK |

## Hallazgos únicos por pantalla (peor caso)

### Inicio Alumno (AsistenciasScreen) (rol: alumno)

| Widget @ ubicación | Máx. px | Combinaciones afectadas |
|---|---|---|
| `Row @ lib/screens/alumnos.dart:275` | 251.0 | 5/15: 320x568@1.3, 320x568@2.0, 360x800@1.3, 360x800@2.0, 412x915@2.0 |
| `Row @ lib/screens/alumnos.dart:670` | 164.0 | 6/15: 320x568@1.0, 320x568@1.3, 320x568@2.0, 360x800@1.3, 360x800@2.0, 412x915@2.0 |
| `Row @ lib/screens/alumnos.dart:384` | 111.0 | 4/15: 320x568@1.3, 320x568@2.0, 360x800@2.0, 412x915@2.0 |

### Inicio Profesor (ProfessorDashboard) (rol: profesor)

| Widget @ ubicación | Máx. px | Combinaciones afectadas |
|---|---|---|
| `Row @ lib/screens/homeprofesor.dart:946` | 2.9 | 1/15: 320x568@2.0 |

### Inicio Tutor (TutorScreen) (rol: tutor)

Otras excepciones (no overflow):
- ListTile background color or ink splashes may be invisible.

### Asistencia por materia (AsistenciaMateriaScreen) (rol: alumno)

| Widget @ ubicación | Máx. px | Combinaciones afectadas |
|---|---|---|
| `Column @ lib/screens/asistencia_materia.dart:139` | 853.0 | 4/15: 320x568@1.3, 320x568@2.0, 360x800@2.0, 412x915@2.0 |
| `Row @ lib/screens/asistencia_materia.dart:292` | 300.0 | 8/15: 320x568@1.0, 320x568@1.3, 320x568@2.0, 360x800@1.3, 360x800@2.0, 412x915@1.3 (+2 más) |

### Tabla de asistencias Profesor (AsistenciasMateriasScreen) (rol: profesor)

| Widget @ ubicación | Máx. px | Combinaciones afectadas |
|---|---|---|
| `Column @ lib/screens/asistencias_materias_screen.dart:477` | 13.0 | 5/15: 320x568@2.0, 360x800@2.0, 412x915@2.0, 600x960@2.0, 1024x768@2.0 |

### Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) (rol: tutor)

| Widget @ ubicación | Máx. px | Combinaciones afectadas |
|---|---|---|
| `Column @ lib/screens/asistencias_materias_screen.dart:477` | 13.0 | 5/15: 320x568@2.0, 360x800@2.0, 412x915@2.0, 600x960@2.0, 1024x768@2.0 |

### Justificantes Alumno (JustificantesAlumnoScreen) (rol: alumno)

Sin desbordes en 15 combinaciones.

### Justificantes Tutor (JustificantesTutorScreen) (rol: tutor)

Sin desbordes en 15 combinaciones.

### Justificantes Profesor (JustificantesProfesorScreen) (rol: profesor)

| Widget @ ubicación | Máx. px | Combinaciones afectadas |
|---|---|---|
| `Row @ lib/screens/justificantes_profesor_screen.dart:238` | 56.0 | 2/15: 320x568@2.0, 360x800@2.0 |

### QR del alumno (QRScreen) (rol: alumno)

| Widget @ ubicación | Máx. px | Combinaciones afectadas |
|---|---|---|
| `Row @ lib/screens/qralumnos.dart:397` | 193.0 | 6/15: 320x568@1.0, 320x568@1.3, 320x568@2.0, 360x800@1.3, 360x800@2.0, 412x915@2.0 |
| `Row @ lib/screens/qralumnos.dart:313` | 51.0 | 2/15: 320x568@2.0, 360x800@2.0 |
| `Row @ lib/screens/qralumnos.dart:624` | 36.0 | 1/15: 320x568@2.0 |

## Tabla completa pantalla x tamaño x escala

| Pantalla | Tamaño | Escala | Resultado | Detalle |
|---|---|---|---|---|
| Inicio Alumno (AsistenciasScreen) | 320x568 | 1.0 | overflow (1) | `Row @ lib/screens/alumnos.dart:670` 22px |
| Inicio Alumno (AsistenciasScreen) | 320x568 | 1.3 | overflow (3) | `Row @ lib/screens/alumnos.dart:670` 65px<br>`Row @ lib/screens/alumnos.dart:384` 8px<br>`Row @ lib/screens/alumnos.dart:275` 65px |
| Inicio Alumno (AsistenciasScreen) | 320x568 | 2.0 | overflow (3) | `Row @ lib/screens/alumnos.dart:670` 164px<br>`Row @ lib/screens/alumnos.dart:384` 111px<br>`Row @ lib/screens/alumnos.dart:275` 251px |
| Inicio Alumno (AsistenciasScreen) | 360x800 | 1.0 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 360x800 | 1.3 | overflow (2) | `Row @ lib/screens/alumnos.dart:670` 25px<br>`Row @ lib/screens/alumnos.dart:275` 25px |
| Inicio Alumno (AsistenciasScreen) | 360x800 | 2.0 | overflow (3) | `Row @ lib/screens/alumnos.dart:670` 124px<br>`Row @ lib/screens/alumnos.dart:384` 71px<br>`Row @ lib/screens/alumnos.dart:275` 211px |
| Inicio Alumno (AsistenciasScreen) | 412x915 | 1.0 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 412x915 | 1.3 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 412x915 | 2.0 | overflow (3) | `Row @ lib/screens/alumnos.dart:670` 72px<br>`Row @ lib/screens/alumnos.dart:384` 19px<br>`Row @ lib/screens/alumnos.dart:275` 159px |
| Inicio Alumno (AsistenciasScreen) | 600x960 | 1.0 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 600x960 | 1.3 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 600x960 | 2.0 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 1024x768 | 1.0 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 1024x768 | 1.3 | OK |  |
| Inicio Alumno (AsistenciasScreen) | 1024x768 | 2.0 | OK |  |
| Inicio Profesor (ProfessorDashboard) | 320x568 | 1.0 | OK |  |
| Inicio Profesor (ProfessorDashboard) | 320x568 | 1.3 | OK |  |
| Inicio Profesor (ProfessorDashboard) | 320x568 | 2.0 | overflow (1) | `Row @ lib/screens/homeprofesor.dart:946` 3px |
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
| Asistencia por materia (AsistenciaMateriaScreen) | 320x568 | 1.0 | overflow (1) | `Row @ lib/screens/asistencia_materia.dart:292` 26px |
| Asistencia por materia (AsistenciaMateriaScreen) | 320x568 | 1.3 | overflow (2) | `Column @ lib/screens/asistencia_materia.dart:139` 160px<br>`Row @ lib/screens/asistencia_materia.dart:292` 109px |
| Asistencia por materia (AsistenciaMateriaScreen) | 320x568 | 2.0 | overflow (2) | `Column @ lib/screens/asistencia_materia.dart:139` 853px<br>`Row @ lib/screens/asistencia_materia.dart:292` 300px |
| Asistencia por materia (AsistenciaMateriaScreen) | 360x800 | 1.0 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 360x800 | 1.3 | overflow (1) | `Row @ lib/screens/asistencia_materia.dart:292` 69px |
| Asistencia por materia (AsistenciaMateriaScreen) | 360x800 | 2.0 | overflow (2) | `Column @ lib/screens/asistencia_materia.dart:139` 300px<br>`Row @ lib/screens/asistencia_materia.dart:292` 260px |
| Asistencia por materia (AsistenciaMateriaScreen) | 412x915 | 1.0 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 412x915 | 1.3 | overflow (1) | `Row @ lib/screens/asistencia_materia.dart:292` 17px |
| Asistencia por materia (AsistenciaMateriaScreen) | 412x915 | 2.0 | overflow (2) | `Column @ lib/screens/asistencia_materia.dart:139` 148px<br>`Row @ lib/screens/asistencia_materia.dart:292` 208px |
| Asistencia por materia (AsistenciaMateriaScreen) | 600x960 | 1.0 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 600x960 | 1.3 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 600x960 | 2.0 | overflow (1) | `Row @ lib/screens/asistencia_materia.dart:292` 20px |
| Asistencia por materia (AsistenciaMateriaScreen) | 1024x768 | 1.0 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 1024x768 | 1.3 | OK |  |
| Asistencia por materia (AsistenciaMateriaScreen) | 1024x768 | 2.0 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 320x568 | 1.0 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 320x568 | 1.3 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 320x568 | 2.0 | overflow (1) | `Column @ lib/screens/asistencias_materias_screen.dart:477` 13px |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 360x800 | 1.0 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 360x800 | 1.3 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 360x800 | 2.0 | overflow (1) | `Column @ lib/screens/asistencias_materias_screen.dart:477` 13px |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 412x915 | 1.0 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 412x915 | 1.3 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 412x915 | 2.0 | overflow (1) | `Column @ lib/screens/asistencias_materias_screen.dart:477` 13px |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 600x960 | 1.0 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 600x960 | 1.3 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 600x960 | 2.0 | overflow (1) | `Column @ lib/screens/asistencias_materias_screen.dart:477` 13px |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 1024x768 | 1.0 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 1024x768 | 1.3 | OK |  |
| Tabla de asistencias Profesor (AsistenciasMateriasScreen) | 1024x768 | 2.0 | overflow (1) | `Column @ lib/screens/asistencias_materias_screen.dart:477` 13px |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 320x568 | 1.0 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 320x568 | 1.3 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 320x568 | 2.0 | overflow (1) | `Column @ lib/screens/asistencias_materias_screen.dart:477` 13px |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 360x800 | 1.0 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 360x800 | 1.3 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 360x800 | 2.0 | overflow (1) | `Column @ lib/screens/asistencias_materias_screen.dart:477` 13px |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 412x915 | 1.0 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 412x915 | 1.3 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 412x915 | 2.0 | overflow (1) | `Column @ lib/screens/asistencias_materias_screen.dart:477` 13px |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 600x960 | 1.0 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 600x960 | 1.3 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 600x960 | 2.0 | overflow (1) | `Column @ lib/screens/asistencias_materias_screen.dart:477` 13px |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 1024x768 | 1.0 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 1024x768 | 1.3 | OK |  |
| Tabla de asistencias Tutor solo lectura (AsistenciasMateriasScreen) | 1024x768 | 2.0 | overflow (1) | `Column @ lib/screens/asistencias_materias_screen.dart:477` 13px |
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
| Justificantes Profesor (JustificantesProfesorScreen) | 320x568 | 2.0 | overflow (1) | `Row @ lib/screens/justificantes_profesor_screen.dart:238` 56px |
| Justificantes Profesor (JustificantesProfesorScreen) | 360x800 | 1.0 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 360x800 | 1.3 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 360x800 | 2.0 | overflow (1) | `Row @ lib/screens/justificantes_profesor_screen.dart:238` 16px |
| Justificantes Profesor (JustificantesProfesorScreen) | 412x915 | 1.0 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 412x915 | 1.3 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 412x915 | 2.0 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 600x960 | 1.0 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 600x960 | 1.3 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 600x960 | 2.0 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 1024x768 | 1.0 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 1024x768 | 1.3 | OK |  |
| Justificantes Profesor (JustificantesProfesorScreen) | 1024x768 | 2.0 | OK |  |
| QR del alumno (QRScreen) | 320x568 | 1.0 | overflow (1) | `Row @ lib/screens/qralumnos.dart:397` 7px |
| QR del alumno (QRScreen) | 320x568 | 1.3 | overflow (1) | `Row @ lib/screens/qralumnos.dart:397` 62px |
| QR del alumno (QRScreen) | 320x568 | 2.0 | overflow (3) | `Row @ lib/screens/qralumnos.dart:313` 51px<br>`Row @ lib/screens/qralumnos.dart:397` 193px<br>`Row @ lib/screens/qralumnos.dart:624` 36px |
| QR del alumno (QRScreen) | 360x800 | 1.0 | OK |  |
| QR del alumno (QRScreen) | 360x800 | 1.3 | overflow (1) | `Row @ lib/screens/qralumnos.dart:397` 22px |
| QR del alumno (QRScreen) | 360x800 | 2.0 | overflow (2) | `Row @ lib/screens/qralumnos.dart:313` 11px<br>`Row @ lib/screens/qralumnos.dart:397` 153px |
| QR del alumno (QRScreen) | 412x915 | 1.0 | OK |  |
| QR del alumno (QRScreen) | 412x915 | 1.3 | OK |  |
| QR del alumno (QRScreen) | 412x915 | 2.0 | overflow (1) | `Row @ lib/screens/qralumnos.dart:397` 101px |
| QR del alumno (QRScreen) | 600x960 | 1.0 | OK |  |
| QR del alumno (QRScreen) | 600x960 | 1.3 | OK |  |
| QR del alumno (QRScreen) | 600x960 | 2.0 | OK |  |
| QR del alumno (QRScreen) | 1024x768 | 1.0 | OK |  |
| QR del alumno (QRScreen) | 1024x768 | 1.3 | OK |  |
| QR del alumno (QRScreen) | 1024x768 | 2.0 | OK |  |
