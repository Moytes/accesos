import 'package:flutter/material.dart';
import '../navigation/role_router.dart';
import '../theme/app_colors.dart';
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
    this.badge = 0,
  });

  /// Contador sobre el ícono (>0 muestra insignia).
  final int badge;
  final IconData icon;
  final IconData? selectedIcon;
  final String label;
  final WidgetBuilder builder;
}

/// Permite a un destino cambiar de pestaña: `RoleShellScope.of(context).select(i)`.
class RoleShellScope extends InheritedWidget {
  const RoleShellScope({
    super.key,
    required this.index,
    required this.select,
    required super.child,
  });

  final int index;
  final void Function(int index) select;

  static RoleShellScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RoleShellScope>();

  static RoleShellScope of(BuildContext context) => maybeOf(context)!;

  @override
  bool updateShouldNotify(RoleShellScope old) => old.index != index;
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
    this.onDestinationSelected,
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

  /// Se invoca al elegir un destino (p. ej. para refrescar contadores).
  final ValueChanged<int>? onDestinationSelected;

  @override
  State<RoleShell> createState() => _RoleShellState();
}

class _RoleShellState extends State<RoleShell> {
  late int _index = widget.initialIndex;
  late final Set<int> _visited = {widget.initialIndex};

  void _select(int i) {
    setState(() {
      _index = i;
      _visited.add(i);
    });
    widget.onDestinationSelected?.call(i);
  }

  Widget _icon(RoleDestination d, bool selected) {
    final icon = Icon(selected ? (d.selectedIcon ?? d.icon) : d.icon);
    if (d.badge <= 0) return icon;
    return Badge(
      backgroundColor: AppColors.primaryDark,
      textColor: Colors.white,
      label: Text(d.badge > 99 ? '99+' : '${d.badge}'),
      child: icon,
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = WindowSizeClass.of(context);
    final dests = widget.destinations;

    final content = RoleShellScope(
        index: _index,
        select: _select,
        child: IndexedStack(
          index: _index,
          children: [
            for (var i = 0; i < dests.length; i++)
              _visited.contains(i)
                  ? Builder(builder: dests[i].builder)
                  : const SizedBox.shrink(),
          ],
        ));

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
                    icon: _icon(d, false),
                    selectedIcon: _icon(d, true),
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
                        icon: _icon(d, false),
                        selectedIcon: _icon(d, true),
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
