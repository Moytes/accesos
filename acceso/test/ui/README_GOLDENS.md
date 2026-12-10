# Pruebas de UI (rediseño por roles) - Fase 0

> Visión general del rediseño, sistema de diseño y navegación por rol: `docs/rediseno_ui.md`.

## Archivos
- `responsive_harness.dart`: harness (matriz de tamaños x escalas, mocks por rol, captura de overflows).
- `responsive_baseline_test.dart`: genera `baseline_report.md` (no falla por overflow) + pruebas **estrictas** de cero overflows (`skip`, tag `responsive-strict`).
- `goldens_baseline_test.dart`: goldens de los roles que NO se rediseñan (Admin, Administrativo, Seguridad, Marketing, Psicólogo, SinAcceso).
- `goldens_antes_test.dart`: goldens "antes" de Alumno, Profesor y Tutor (referencia visual; tag `goldens-antes`).
- `goldens_despues_test.dart`: goldens "después" del Inicio de Alumno, Profesor y Tutor (360x800 y 1024x768; tag `goldens-despues`).
- `alumno/`, `profesor/`, `tutor/`, `shells/`, `components/`, `theme_test.dart`: flujos con mocks, accesibilidad y componentes.
- `../../dart_test.yaml`: declara los tags y los marca como skip por defecto.

## Fuente en goldens
Se usa **Ahem** (la fuente por defecto de `flutter_test`): cada carácter se dibuja como un
bloque cuadrado, por eso el texto aparece como rectángulos y los iconos Material como cajas.
No se carga Roboto en los goldens para que sean deterministas entre máquinas.
El reporte de desbordes (`baseline_report.md`), en cambio, mide con **Roboto del SDK**
(`$FLUTTER_ROOT/bin/cache/artifacts/material_fonts`) si está disponible; con Ahem los
desbordes se sobreestiman.

## Comandos
- Todo (sin los tags en skip): `flutter test`
- Regenerar goldens de línea base: `flutter test --update-goldens test/ui/goldens_baseline_test.dart`
- Verificar goldens de línea base: `flutter test test/ui/goldens_baseline_test.dart`
- Regenerar goldens "antes" (solo referencia): `flutter test --run-skipped --tags goldens-antes --update-goldens test/ui/goldens_antes_test.dart`
- Regenerar el reporte: `flutter test test/ui/responsive_baseline_test.dart`
- Modo estricto (0 overflows): ACTIVO para Alumno, Profesor y Tutor en `responsive_baseline_test.dart` (corre con `flutter test`).
- Regenerar goldens "después": `flutter test --run-skipped --tags goldens-despues --update-goldens test/ui/goldens_despues_test.dart`

## Tolerancia de los goldens de línea base
Algunas pantallas muestran la fecha de hoy (`DateTime.now()`), que cambia el ancho del texto
incluso con Ahem. El comparador acepta hasta 0.1 % de píxeles distintos (`kGoldenTolerance`) e imprime `GOLDEN-DIFF archivo: x %` en cada comparación (no se pudo fijar la fecha: las pantallas usan `DateTime.now()` directo, que `withClock` del paquete `clock` no afecta);
un cambio real de tema (colores, AppBar, espaciados) lo supera.

## Goldens "antes"
No corren por defecto (skip por tag), por lo que no fallarán cuando Alumno/Profesor/Tutor
cambien. Si se ejecutan a propósito tras el rediseño, fallarán o requerirán `--update-goldens`
(es lo esperado: son el "antes").

