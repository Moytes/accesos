// Fase 2: pruebas de los componentes compartidos (lib/ui).
import 'package:acceso/service/api_result.dart';
import 'package:acceso/service/session_service.dart';
import 'package:acceso/ui/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../responsive_harness.dart';

Widget _scaffold(Widget body) => Scaffold(body: body);

final _rows = [
  for (var i = 1; i <= 8; i++)
    {
      'nombre': i == 1
          ? 'María Fernanda López Hernández de la Cruz'
          : 'Alumno de Ejemplo $i',
      'matricula': '20210001$i',
      'estado': i.isEven ? 'Presente' : 'Falta',
    },
];

ResponsiveTable<Map<String, String>> _table({
  bool readOnly = false,
  void Function(Map<String, String>, int)? onTap,
}) =>
    ResponsiveTable<Map<String, String>>(
      readOnly: readOnly,
      onCellTap: onTap,
      columns: [
        ResponsiveColumn(
            label: 'Alumno',
            width: 160,
            cell: (c, r) => Text(r['nombre']!, maxLines: 2)),
        ResponsiveColumn(
            label: 'Matrícula', cell: (c, r) => Text(r['matricula']!)),
        ResponsiveColumn(
            label: 'Estado', width: 140, cell: (c, r) => Text(r['estado']!)),
      ],
      rows: [for (final r in _rows) r.cast<String, String>()],
    );

List<RoleDestination> _dests() => [
      for (final n in [
        'Inicio',
        'Justificantes',
        'Asistencias',
        'Avisos',
        'Perfil'
      ])
        RoleDestination(
          icon: Icons.circle_outlined,
          label: n,
          builder: (_) => Center(child: Text('Contenido $n')),
        ),
    ];

/// Componentes bajo prueba: nombre -> constructor.
final Map<String, Widget Function()> _samples = {
  'AppTopBar': () => Scaffold(
        appBar: AppTopBar(
          title: 'Un título bastante largo para la barra superior',
          subtitle: 'Subtítulo con información adicional',
          actions: [
            for (final n in ['Uno', 'Dos', 'Tres', 'Cuatro'])
              AppAction(icon: Icons.settings, label: n, onPressed: () {}),
          ],
        ),
        body: const SizedBox(),
      ),
  'ContentFrame': () => _scaffold(const ContentFrame(
      child: Text('Contenido centrado con ancho máximo de 840'))),
  'SectionHeader': () => _scaffold(SectionHeader(
        title: 'Programación de Dispositivos Móviles Avanzada',
        subtitle: 'Resumen de la semana',
        actionLabel: 'Ver todo',
        onAction: () {},
      )),
  'KpiGrid': () => _scaffold(SingleChildScrollView(
        child: KpiGrid(children: [
          KpiCard(
              label: 'Asistencia promedio del grupo',
              value: '92%',
              icon: Icons.check),
          KpiCard(
              label: 'Justificantes pendientes',
              value: '12',
              icon: Icons.assignment,
              onTap: () {}),
          const KpiCard(label: 'Faltas', value: '1234', icon: Icons.cancel),
          const KpiCard(label: 'Retardos', value: '5', icon: Icons.schedule),
        ]),
      )),
  'AppListTile': () => _scaffold(ListView(children: [
        AppListTile(
          title: 'Programación de Dispositivos Móviles Avanzada',
          subtitle: 'Dra. Ana María Estrada Villalobos',
          leading: const Icon(Icons.book),
          trailing: const Icon(Icons.chevron_right),
          onTap: () {},
        ),
        const AppListTile(title: 'Sin acción'),
      ])),
  'StatusChip': () => _scaffold(Builder(
        builder: (context) => Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in AsistenciaEstado.values)
            StatusChip.asistenciaOf(context, e),
          for (final e in JustificanteEstado.values)
            StatusChip.justificanteOf(context, e),
          for (final e in CitaEstado.values) StatusChip.citaOf(context, e),
        ]),
      )),
  'Botones': () => _scaffold(Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          PrimaryButton(
              label: 'Guardar justificante con evidencia',
              onPressed: () {},
              icon: Icons.save,
              expand: true),
          const SizedBox(height: 8),
          PrimaryButton(label: 'Enviando', onPressed: () {}, loading: true),
          const SizedBox(height: 8),
          SecondaryButton(label: 'Cancelar', onPressed: () {}, expand: true),
        ]),
      )),
  'AppTextField': () => _scaffold(const Padding(
        padding: EdgeInsets.all(16),
        child: AppTextField(
            label: 'Motivo de la inasistencia',
            hint: 'Describe el motivo',
            prefixIcon: Icons.edit),
      )),
  'AsyncView datos': () => _scaffold(AsyncView<List<String>>(
        result: ApiResult.success(
            ['Elemento de lista número uno', 'Elemento de lista número dos']),
        builder: (c, d) =>
            ListView(children: [for (final s in d) AppListTile(title: s)]),
      )),
  'AsyncView desde caché': () => _scaffold(AsyncView<List<String>>(
        result: ApiResult.success(['Elemento de lista número uno'],
            fromCache: true),
        builder: (c, d) =>
            ListView(children: [for (final s in d) AppListTile(title: s)]),
      )),
  'AsyncView vacío': () => _scaffold(AsyncView<List<String>>(
        result: ApiResult.success(<String>[]),
        builder: (c, d) => const SizedBox(),
        emptyTitle: 'Aún no hay justificantes',
        emptyMessage: 'Cuando envíes uno aparecerá aquí.',
        emptyActionLabel: 'Crear justificante',
        onEmptyAction: () {},
      )),
  'AsyncView error': () => _scaffold(AsyncView<List<String>>(
        result:
            ApiResult.failure(statusCode: 500, message: 'Falla del servidor'),
        builder: (c, d) => const SizedBox(),
        onRetry: () {},
      )),
  'AsyncView carga': () => _scaffold(AsyncView<List<String>>(
        result: null,
        builder: (c, d) => const SizedBox(),
      )),
  'AppDialog': () => Scaffold(
        body: Center(
          child: AppDialog(
            title: 'Confirmar acción con título largo',
            content: Text('Texto largo. ' * 40),
            actions: [
              TextButton(onPressed: () {}, child: const Text('Cancelar')),
              FilledButton(onPressed: () {}, child: const Text('Aceptar')),
            ],
          ),
        ),
      ),
  'ResponsiveTable': () => _scaffold(_table()),
  'ResponsiveTable solo lectura': () => _scaffold(_table(readOnly: true)),
  'RoleShell': () => RoleShell(
        destinations: _dests(),
        title: 'Control+ Alumno',
        subtitle: 'María Fernanda López Hernández',
        userId: 'u1',
        currentRole: 'alumno',
        actions: [
          AppAction(
              icon: Icons.notifications,
              label: 'Avisos',
              onPressed: () {},
              badge: 3),
          AppAction(
              icon: Icons.logout, label: 'Cerrar sesión', onPressed: () {}),
        ],
      ),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadRobotoFromSdk);
  setUp(setUpHarnessServices);
  tearDown(() {
    tearDownHarnessServices();
    SessionService().dispose();
  });

  group('WindowSizeClass', () {
    test('límites 600 / 840 / 1200', () {
      expect(WindowSizeClass.fromWidth(599.9), WindowSizeClass.compact);
      expect(WindowSizeClass.fromWidth(600), WindowSizeClass.medium);
      expect(WindowSizeClass.fromWidth(839.9), WindowSizeClass.medium);
      expect(WindowSizeClass.fromWidth(840), WindowSizeClass.expanded);
      expect(WindowSizeClass.fromWidth(1199.9), WindowSizeClass.expanded);
      expect(WindowSizeClass.fromWidth(1200), WindowSizeClass.large);
    });
  });

  group('matriz 5 tamaños x 3 escalas sin overflow', () {
    _samples.forEach((nombre, build) {
      testWidgets(nombre, (tester) async {
        final screen = HarnessScreen(nombre, 'ui', build);
        final fallos = <String>[];
        for (final size in kHarnessSizes) {
          for (final scale in kHarnessScales) {
            final r = await probeScreen(tester, screen, size, scale);
            for (final f in r.overflows) {
              fallos.add('${sizeLabel(size)} x${scaleLabel(scale)}: $f');
            }
            for (final e in r.otherErrors) {
              fallos.add('${sizeLabel(size)} x${scaleLabel(scale)}: $e');
            }
          }
        }
        expect(fallos, isEmpty, reason: fallos.join('\n'));
      });
    });
  });

  group('guías de accesibilidad (360x800 x1.0 y x2.0)', () {
    _samples.forEach((nombre, build) {
      for (final scale in const [1.0, 2.0]) {
        testWidgets('$nombre x$scale', (tester) async {
          final handle = tester.ensureSemantics();
          applyViewConfig(tester, const Size(360, 800), scale);
          addTearDown(() => resetViewConfig(tester));
          await tester.pumpWidget(harnessApp(build()));
          await pumpFrames(tester);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          await unmountTree(tester);
          handle.dispose();
        });
      }
    });
  });

  group('StatusChip', () {
    testWidgets('siempre ícono + etiqueta', (tester) async {
      await tester.pumpWidget(harnessApp(_samples['StatusChip']!()));
      for (final label in [
        'Presente',
        'Retardo',
        'Falta',
        'Justificado',
        'Pendiente',
        'Aprobado',
        'Rechazado',
        'Agendada',
        'Completada',
        'Cancelada',
        'No asistió',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      // Un ícono por chip (11 chips).
      expect(
        find.descendant(
            of: find.byType(StatusChip), matching: find.byType(Icon)),
        findsNWidgets(11),
      );
      expect(CitaEstado.parse('no_asistio'), CitaEstado.noAsistio);
    });
  });

  group('RoleShell', () {
    testWidgets('NavigationBar en compact, sin rail', (tester) async {
      applyViewConfig(tester, const Size(599, 900), 1.0);
      addTearDown(() => resetViewConfig(tester));
      await tester.pumpWidget(harnessApp(_samples['RoleShell']!()));
      await pumpFrames(tester);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      await unmountTree(tester);
    });

    testWidgets('NavigationRail en 600+ y extendida desde 1200',
        (tester) async {
      for (final (w, extended) in [
        (600.0, false),
        (1024.0, false),
        (1280.0, true)
      ]) {
        applyViewConfig(tester, Size(w, 900), 1.0);
        await tester.pumpWidget(harnessApp(_samples['RoleShell']!()));
        await pumpFrames(tester);
        expect(find.byType(NavigationBar), findsNothing, reason: '$w');
        final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
        expect(rail.extended, extended, reason: '$w');
        await unmountTree(tester);
      }
      resetViewConfig(tester);
    });

    testWidgets('cambia de destino y mantiene el contenido', (tester) async {
      applyViewConfig(tester, const Size(360, 800), 1.0);
      addTearDown(() => resetViewConfig(tester));
      await tester.pumpWidget(harnessApp(_samples['RoleShell']!()));
      await pumpFrames(tester);
      expect(find.text('Contenido Inicio'), findsOneWidget);
      await tester.tap(find.text('Avisos'));
      await pumpFrames(tester);
      expect(find.text('Contenido Avisos'), findsOneWidget);
      await unmountTree(tester);
    });
  });

  group('AsyncView', () {
    testWidgets('carga, vacío, error con reintento, datos y caché',
        (tester) async {
      var retried = 0;
      var emptyTapped = 0;
      Widget view(ApiResult<List<String>>? r) => harnessApp(_scaffold(
            AsyncView<List<String>>(
              result: r,
              onRetry: () => retried++,
              emptyTitle: 'Nada aquí',
              emptyActionLabel: 'Crear',
              onEmptyAction: () => emptyTapped++,
              builder: (c, d) => Text('datos:${d.join(',')}'),
            ),
          ));

      await tester.pumpWidget(view(null));
      expect(find.bySemanticsLabel('Cargando'), findsOneWidget);

      await tester.pumpWidget(view(ApiResult.success(<String>[])));
      expect(find.text('Nada aquí'), findsOneWidget);
      await tester.tap(find.text('Crear'));
      expect(emptyTapped, 1);

      await tester.pumpWidget(view(ApiResult.failure(statusCode: 403)));
      expect(find.text('No tienes permiso para esta acción.'), findsOneWidget);
      await tester.tap(find.text('Reintentar'));
      expect(retried, 1);

      await tester.pumpWidget(view(ApiResult.success(['a', 'b'])));
      expect(find.text('datos:a,b'), findsOneWidget);

      await tester.pumpWidget(view(ApiResult.success(['a'], fromCache: true)));
      expect(find.text('datos:a'), findsOneWidget);
      expect(find.textContaining('datos guardados'), findsOneWidget);
    });
  });

  group('ResponsiveTable', () {
    testWidgets('lista de tarjetas en compact', (tester) async {
      applyViewConfig(tester, const Size(360, 800), 1.0);
      addTearDown(() => resetViewConfig(tester));
      await tester.pumpWidget(harnessApp(_scaffold(_table())));
      expect(
          find.byKey(const ValueKey('responsive-table-cards')), findsOneWidget);
      expect(find.byKey(const ValueKey('responsive-table-grid')), findsNothing);
    });

    testWidgets('tabla en expanded; solo lectura ignora toques',
        (tester) async {
      applyViewConfig(tester, const Size(1024, 768), 1.0);
      addTearDown(() => resetViewConfig(tester));
      final taps = <String>[];
      await tester.pumpWidget(harnessApp(
          _scaffold(_table(readOnly: true, onTap: (r, c) => taps.add('x')))));
      expect(
          find.byKey(const ValueKey('responsive-table-grid')), findsOneWidget);
      expect(
          find.byKey(const ValueKey('responsive-table-cards')), findsNothing);
      await tester.tap(find.text('Alumno de Ejemplo 2'));
      expect(taps, isEmpty);

      await tester.pumpWidget(harnessApp(
          _scaffold(_table(onTap: (r, c) => taps.add(r['nombre']!)))));
      await tester.tap(find.text('Alumno de Ejemplo 2'));
      expect(taps, ['Alumno de Ejemplo 2']);
    });

    testWidgets('el scroll vertical de ambas mitades va sincronizado',
        (tester) async {
      applyViewConfig(tester, const Size(1024, 300), 1.0);
      addTearDown(() => resetViewConfig(tester));
      await tester.pumpWidget(harnessApp(_scaffold(_table())));
      final lists = find.byType(ListView);
      expect(lists, findsNWidgets(2));
      await tester.drag(lists.first, const Offset(0, -150));
      await tester.pump();
      final a = tester.state<ScrollableState>(
          find.descendant(of: lists.at(0), matching: find.byType(Scrollable)));
      final b = tester.state<ScrollableState>(
          find.descendant(of: lists.at(1), matching: find.byType(Scrollable)));
      expect(a.position.pixels, greaterThan(0));
      expect(b.position.pixels, a.position.pixels);
    });
  });

  group('Diálogos y hojas', () {
    testWidgets('AppBottomSheet y ConfirmLogoutDialog no desbordan',
        (tester) async {
      for (final size in kHarnessSizes) {
        final res = await runIgnoringFlutterErrors(() async {
          applyViewConfig(tester, size, 2.0);
          await tester.pumpWidget(harnessApp(Builder(
            builder: (context) => Scaffold(
              body: Column(children: [
                TextButton(
                    onPressed: () => AppBottomSheet.show<void>(context,
                        title: 'Hoja',
                        builder: (_) => Text('Contenido largo. ' * 60)),
                    child: const Text('hoja')),
                TextButton(
                    onPressed: () => ConfirmLogoutDialog.confirm(context),
                    child: const Text('salir')),
              ]),
            ),
          )));
          await tester.tap(find.text('hoja'));
          await pumpFrames(tester);
          expect(find.text('Hoja'), findsOneWidget);
          tester.state<NavigatorState>(find.byType(Navigator)).pop();
          await pumpFrames(tester);
          await tester.tap(find.text('salir'));
          await pumpFrames(tester);
          expect(find.text('¿Cerrar sesión?'), findsOneWidget);
          await tester.tap(find.text('Cancelar'));
          await pumpFrames(tester);
          await unmountTree(tester);
        });
        expect(res.overflows, isEmpty,
            reason: '${sizeLabel(size)}: ${res.overflows}');
        resetViewConfig(tester);
      }
    });
  });
}
