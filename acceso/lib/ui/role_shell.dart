import 'package:flutter/material.dart';
import '../navigation/role_router.dart';
import '../service/session_wrapper.dart';
import 'app_top_bar.dart';
import 'window_size_class.dart';

/// Destino de navegación de un rol.
class RoleDestination {
  const RoleDestination({
    required this.icon,
    required this.label,
    required this.builder,
    this.selectedIcon,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String label;
  final WidgetBuilder builder;
}

/// Andamio por rol: NavigationBar (compact) o NavigationRail (medium+;
/// extendida desde 1200), barra superior, [SessionWrapper] UNA sola vez
/// (inactividad + banner offline sobre la barra) y selector de cambio de rol.
///
/// Las pantallas de los destinos NO deben traer su propio Scaffold/AppBar ni
/// su SessionWrapper.
class RoleShell extends StatefulWidget {
  const RoleShell({
    super.key,
    required this.destinations,
    required this.title,
    required this.userId,
    required this.currentRole,
    this.subtitle,
    this.nombre,
    this.actions = const [],
    this.initialIndex = 0,
    this.showRoleSwitcher = true,
  }) : assert(destinations.length >= 2);

  final List<RoleDestination> destinations;
  final String title;
  final String? subtitle;
  final String userId;
  final String? nombre;

  /// Rol activo (clave del backend: alumno, profesor, tutor...).
  final String currentRole;
  final List<AppAction> actions;
  final int initialIndex;
  final bool showRoleSwitcher;

  @override
  State<RoleShell> createState() => _RoleShellState();
}

class _RoleShellState extends State<RoleShell> {
  late int _index = widget.initialIndex;
  late final Set<int> _visited = {widget.initialIndex};

  void _select(int i) => setState(() {
        _index = i;
        _visited.add(i);
      });

  @override
  Widget build(BuildContext context) {
    final size = WindowSizeClass.of(context);
    final dests = widget.destinations;

    final content = IndexedStack(
      index: _index,
      children: [
        for (var i = 0; i < dests.length; i++)
          _visited.contains(i)
              ? Builder(builder: dests[i].builder)
              : const SizedBox.shrink(),
      ],
    );

    final Widget body;
    if (size.usesRail) {
      final extended = size == WindowSizeClass.large;
      body = Row(
        children: [
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: NavigationRail(
              selectedIndex: _index,
              onDestinationSelected: _select,
              extended: extended,
              labelType: extended
                  ? NavigationRailLabelType.none
                  : NavigationRailLabelType.all,
              destinations: [
                for (final d in dests)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon ?? d.icon),
                    label: Text(d.label),
                  ),
              ],
            ),
          ),
          const VerticalDivider(width: 1, thickness: 1),
          Expanded(child: content),
        ],
      );
    } else {
      body = content;
    }

    return SessionWrapper(
      // El banner offline queda por encima de la NavigationBar (80 dp).
      bannerBottomOffset: size.isCompact ? 12 + 80 : 12,
      child: Scaffold(
        appBar: AppTopBar(
          title: widget.title,
          subtitle: widget.subtitle,
          actions: widget.actions,
          automaticallyImplyLeading: false,
          trailing: [
            if (widget.showRoleSwitcher)
              RoleSwitcherButton(
                currentRole: widget.currentRole,
                userId: widget.userId,
                nombre: widget.nombre,
              ),
          ],
        ),
        body: body,
        bottomNavigationBar: size.isCompact
            ? MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: NavigationBar(
                  selectedIndex: _index,
                  onDestinationSelected: _select,
                  destinations: [
                    for (final d in dests)
                      NavigationDestination(
                        icon: Icon(d.icon),
                        selectedIcon: Icon(d.selectedIcon ?? d.icon),
                        label: d.label,
                      ),
                  ],
                ),
              )
            : null,
      ),
    );
  }
}
