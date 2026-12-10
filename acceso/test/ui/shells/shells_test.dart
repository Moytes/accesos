// Fase 3 (DEV-06): navegación por rol con RoleShell.
import 'package:acceso/screens/alumnos.dart';
import 'package:acceso/screens/homeprofesor.dart';
import 'package:acceso/screens/tutor_screen.dart';
import 'package:acceso/service/api_client.dart';
import 'package:acceso/service/session_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import '../responsive_harness.dart';

class _Rol {
  const _Rol(
      this.nombre, this.build, this.destinos, this.masItems, this.prohibidos);

  final String nombre;
  final Widget Function() build;
  final List<String> destinos;

  /// Elementos de la pestaña Más (sin contar "Cerrar sesión").
  final List<String> masItems;

  /// Textos que NO deben aparecer en ninguna parte visible del rol.
  final List<String> prohibidos;
}

final _roles = <_Rol>[
  _Rol(
    'alumno',
    () => const AsistenciasScreen(userId: kAlumnoId, nombre: 'María López'),
    ['Inicio', 'Asistencia', 'Justificantes', 'Avisos', 'Más'],
    ['Kárdex', 'Psicología', 'Noticias', 'Mis registros', 'Perfil'],
    [
      'Clases',
      'Hoy',
      'Grupos',
      'Solicitar salón',
      'QR para iniciar o cerrar clase'
    ],
  ),
  _Rol(
    'profesor',
    () => const ProfessorDashboard(userId: kProfesorId, nombre: 'Ana Estrada'),
    ['Hoy', 'Clases', 'Justificantes', 'Avisos', 'Más'],
    ['Solicitar salón', 'Noticias', 'Perfil'],
    ['Psicología', 'Citas', 'Kárdex', 'Mis registros', 'Grupos'],
  ),
  _Rol(
    'tutor',
    () => const TutorScreen(userId: kTutorId, nombre: 'Roberto Sánchez'),
    ['Inicio', 'Grupos', 'Justificantes', 'Más'],
    ['Noticias', 'Perfil'],
    ['Psicología', 'Citas', 'Kárdex', 'Solicitar salón', 'Clases', 'Avisos'],
  ),
];

Finder _navLabel(String t, {required bool rail}) => find.descendant(
      of: find.byType(rail ? NavigationRail : NavigationBar),
      matching: find.text(t),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadRobotoFromSdk);
  setUp(setUpHarnessServices);
  tearDown(() {
    tearDownHarnessServices();
    SessionService().dispose();
  });

  for (final rol in _roles) {
    group('Shell ${rol.nombre}', () {
      for (final (label, size, rail) in [
        ('compact 360x800', const Size(360, 800), false),
        ('expanded 1024x768', const Size(1024, 768), true),
      ]) {
        testWidgets('solo sus destinos y navegación correcta ($label)',
            (tester) async {
          applyViewConfig(tester, size, 1.0);
          addTearDown(() => resetViewConfig(tester));
          await tester.pumpWidget(harnessApp(rol.build()));
          await pumpFrames(tester);

          expect(
              find.byType(NavigationBar), rail ? findsNothing : findsOneWidget);
          expect(find.byType(NavigationRail),
              rail ? findsOneWidget : findsNothing);
          final destinos = rail
              ? tester
                  .widget<NavigationRail>(find.byType(NavigationRail))
                  .destinations
                  .length
              : tester
                  .widget<NavigationBar>(find.byType(NavigationBar))
                  .destinations
                  .length;
          expect(destinos, rol.destinos.length);
          for (final d in rol.destinos) {
            expect(_navLabel(d, rail: rail), findsOneWidget, reason: d);
          }
          for (final p in rol.prohibidos) {
            expect(_navLabel(p, rail: rail), findsNothing, reason: p);
          }

          // Pestaña "Más": sus elementos y ningún prohibido.
          await tester.tap(_navLabel('Más', rail: rail));
          await pumpFrames(tester);
          for (final m in rol.masItems) {
            expect(find.text(m), findsOneWidget, reason: m);
          }
          expect(find.text('Cerrar sesión'), findsOneWidget);
          for (final p in rol.prohibidos) {
            if (rol.destinos.contains(p)) continue;
            expect(find.text(p), findsNothing, reason: 'prohibido: $p');
          }
          await unmountTree(tester);
        });
      }
    });
  }

  group('Reglas por rol', () {
    testWidgets('alumno: QR para pase de lista, sin QR de clase ni Clases',
        (tester) async {
      applyViewConfig(tester, const Size(360, 800), 1.0);
      addTearDown(() => resetViewConfig(tester));
      await tester.pumpWidget(harnessApp(_roles[0].build()));
      await pumpFrames(tester);
      expect(find.text('QR para pase de lista'), findsOneWidget);
      expect(find.textContaining('iniciar o cerrar clase'), findsNothing);
      expect(find.text('Clases'), findsNothing);
      await unmountTree(tester);
    });

    testWidgets('profesor: QR para iniciar o cerrar clase y sin campana',
        (tester) async {
      applyViewConfig(tester, const Size(360, 800), 1.0);
      addTearDown(() => resetViewConfig(tester));
      await tester.pumpWidget(harnessApp(_roles[1].build()));
      await pumpFrames(tester);
      expect(find.text('QR para iniciar o cerrar clase'), findsOneWidget);
      expect(find.byTooltip('Notificaciones'), findsNothing);
      await unmountTree(tester);
    });

    testWidgets('tutor: sin QR ni psicología en Inicio', (tester) async {
      applyViewConfig(tester, const Size(360, 800), 1.0);
      addTearDown(() => resetViewConfig(tester));
      await tester.pumpWidget(harnessApp(_roles[2].build()));
      await pumpFrames(tester);
      expect(find.textContaining('QR'), findsNothing);
      expect(find.textContaining('Psicolog'), findsNothing);
      expect(find.text('Lista oficial de asistencia'), findsOneWidget);
      await unmountTree(tester);
    });
  });

  group('Estado de pestañas y sesión', () {
    testWidgets('cambiar de pestaña conserva el estado (no recarga)',
        (tester) async {
      var cargasDatos = 0;
      ApiClient().configureForTest(
        token: 't',
        httpClient: MockClient((req) async {
          if (req.url.path.endsWith('/datos')) cargasDatos++;
          return harnessHandler(req);
        }),
      );
      applyViewConfig(tester, const Size(360, 800), 1.0);
      addTearDown(() => resetViewConfig(tester));
      await tester.pumpWidget(harnessApp(_roles[0].build()));
      await pumpFrames(tester);

      // El Inicio ya cargó /datos una vez (grupo y materias).
      expect(cargasDatos, 1);
      await tester.tap(_navLabel('Asistencia', rail: false));
      await pumpFrames(tester);
      expect(cargasDatos, 2);
      expect(find.text('Registro de asistencias'), findsOneWidget);

      await tester.tap(_navLabel('Avisos', rail: false));
      await pumpFrames(tester);
      await tester.tap(_navLabel('Asistencia', rail: false));
      await pumpFrames(tester);
      expect(cargasDatos, 2, reason: 'la pestaña conserva su estado');
      await unmountTree(tester);
    });

    testWidgets('el contador de avisos sin leer aparece en la pestaña Avisos',
        (tester) async {
      applyViewConfig(tester, const Size(360, 800), 1.0);
      addTearDown(() => resetViewConfig(tester));
      await tester.pumpWidget(harnessApp(_roles[0].build()));
      await pumpFrames(tester);
      // El mock devuelve count = 3.
      expect(
        find.descendant(
            of: find.byType(NavigationBar), matching: find.text('3')),
        findsOneWidget,
      );
      await unmountTree(tester);
    });

    testWidgets('cerrar sesión usa ConfirmLogoutDialog y llama al logout',
        (tester) async {
      final llamadas = <String>[];
      ApiClient().configureForTest(
        token: 't',
        httpClient: MockClient((req) async {
          llamadas.add('${req.method} ${req.url.path}');
          return harnessHandler(req);
        }),
      );
      applyViewConfig(tester, const Size(360, 800), 1.0);
      addTearDown(() => resetViewConfig(tester));
      await tester.pumpWidget(harnessApp(_roles[2].build()));
      await pumpFrames(tester);
      await tester.tap(_navLabel('Más', rail: false));
      await pumpFrames(tester);

      // Cancelar no cierra.
      await tester.tap(find.text('Cerrar sesión'));
      await pumpFrames(tester);
      expect(find.text('¿Cerrar sesión?'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await pumpFrames(tester);
      expect(llamadas.where((l) => l.contains('/auth/logout')), isEmpty);

      // Confirmar llama a /auth/logout.
      await tester.tap(find.text('Cerrar sesión'));
      await pumpFrames(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Cerrar sesión'));
      await pumpFrames(tester);
      expect(llamadas.where((l) => l.contains('/auth/logout')), isNotEmpty);
      await unmountTree(tester);
    });
  });

  group('estructura sin overflow (5 tamaños x 3 escalas)', () {
    for (final rol in _roles) {
      testWidgets('${rol.nombre}: RoleShell/pestañas sin overflow propio',
          (tester) async {
        final screen =
            HarnessScreen('Shell ${rol.nombre}', rol.nombre, rol.build);
        final propios = <String>[];
        final internos = <String>[];
        for (final size in kHarnessSizes) {
          for (final scale in kHarnessScales) {
            final r = await probeScreen(tester, screen, size, scale);
            for (final f in r.overflows) {
              final txt = '${sizeLabel(size)} x${scaleLabel(scale)}: $f';
              // Estructura = lib/ui y lib/navigation; el resto son pantallas
              // internas aún sin rediseñar (se reportan, no bloquean).
              if (f.location.startsWith('lib/ui/') ||
                  f.location.startsWith('lib/navigation/')) {
                propios.add(txt);
              } else {
                internos.add(txt);
              }
            }
          }
        }
        debugPrint('[${rol.nombre}] overflows de pantallas internas: '
            '${internos.length}${internos.isEmpty ? '' : '\n  ${internos.toSet().take(6).join('\n  ')}'}');
        expect(propios, isEmpty, reason: propios.join('\n'));
      });
    }
  });
}
