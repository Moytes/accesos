import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Acción de la barra superior.
class AppAction {
  const AppAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.badge = 0,
  });

  final IconData icon;

  /// Tooltip / etiqueta semántica / texto en el menú de desbordamiento.
  final String label;
  final VoidCallback onPressed;

  /// Contador (>0 muestra una insignia).
  final int badge;
}

/// Barra superior: título, subtítulo y máximo 2 acciones visibles; el resto
/// va en un menú de desbordamiento. Los textos escalan hasta 1.3x en la barra.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.trailing = const [],
    this.leading,
    this.automaticallyImplyLeading = true,
    this.bottom,
  });

  /// Pestañas u otro widget bajo la barra (p. ej. TabBar).
  final PreferredSizeWidget? bottom;

  static const int maxVisibleActions = 2;

  final String title;
  final String? subtitle;
  final List<AppAction> actions;

  /// Widgets extra antes de las acciones (p. ej. selector de rol).
  final List<Widget> trailing;
  final Widget? leading;
  final bool automaticallyImplyLeading;

  @override
  Size get preferredSize =>
      Size.fromHeight((subtitle == null ? kToolbarHeight : 72) +
          (bottom?.preferredSize.height ?? 0));

  Widget _icon(AppAction a) => a.badge > 0
      ? Badge(
          // Insignia dorada solo sobre #003366 (AppBar), texto azul: contraste alto.
          backgroundColor: AppColors.badgeGold,
          textColor: AppColors.primaryDark,
          label: Text('${a.badge}'),
          child: Icon(a.icon),
        )
      : Icon(a.icon);

  @override
  Widget build(BuildContext context) {
    final visible = actions.take(maxVisibleActions).toList();
    final overflow = actions.skip(maxVisibleActions).toList();
    return AppBar(
      automaticallyImplyLeading: automaticallyImplyLeading,
      leading: leading,
      toolbarHeight: subtitle == null ? kToolbarHeight : 72,
      bottom: bottom,
      title: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
            if (subtitle != null)
              Text(
                subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.white,
                    ),
              ),
          ],
        ),
      ),
      actions: [
        ...trailing,
        for (final a in visible)
          IconButton(
            tooltip: a.label,
            icon: _icon(a),
            onPressed: a.onPressed,
          ),
        if (overflow.isNotEmpty)
          PopupMenuButton<AppAction>(
            tooltip: 'Más opciones',
            icon: const Icon(Icons.more_vert),
            onSelected: (a) => a.onPressed(),
            itemBuilder: (_) => [
              for (final a in overflow)
                PopupMenuItem<AppAction>(
                  value: a,
                  child: Row(
                    children: [
                      Icon(a.icon, size: 20),
                      const SizedBox(width: 12),
                      Flexible(child: Text(a.label)),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
