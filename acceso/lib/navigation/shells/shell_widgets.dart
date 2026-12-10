import 'package:flutter/material.dart';
import '../../screens/qralumnos.dart';
import '../../theme/app_spacing.dart';
import '../../ui/ui.dart';

/// Tarjeta de bienvenida con botón de QR (alumno y profesor).
class ShellWelcomeCard extends StatelessWidget {
  const ShellWelcomeCard({
    super.key,
    required this.userId,
    required this.nombre,
    this.qrLabel,
    this.subtitle,
  });

  final String userId;
  final String nombre;

  /// null: sin botón de QR (p. ej. Tutor).
  final String? qrLabel;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            Text(
              '¡Bienvenid@ $nombre!',
              textAlign: TextAlign.center,
              style: t.titleLarge?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            if (subtitle != null)
              Text(subtitle!,
                  textAlign: TextAlign.center,
                  style:
                      t.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
            if (qrLabel != null) ...[
              const SizedBox(height: AppSpacing.md),
              PrimaryButton(
                label: qrLabel!,
                icon: Icons.qr_code,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => QRScreen(userId: userId)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Fila de acceso rápido dentro de una tarjeta.
class ShellQuickLink {
  const ShellQuickLink({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.badge = 0,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final int badge;
}

/// Lista de accesos rápidos (AppListTile) con separadores.
class ShellQuickLinks extends StatelessWidget {
  const ShellQuickLinks({super.key, required this.links});

  final List<ShellQuickLink> links;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < links.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            AppListTile(
              leading: Icon(links[i].icon, color: scheme.secondary),
              title: links[i].title,
              subtitle: links[i].subtitle,
              trailing: links[i].badge > 0
                  ? Badge(
                      backgroundColor: scheme.primary,
                      label: Text('${links[i].badge}'),
                      child: const Icon(Icons.chevron_right),
                    )
                  : const Icon(Icons.chevron_right),
              onTap: links[i].onTap,
            ),
          ],
        ],
      ),
    );
  }
}

/// Elemento de la pestaña "Más".
class MoreItem {
  const MoreItem({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
}

/// Pestaña "Más": lista de módulos secundarios + Cerrar sesión
/// ([ConfirmLogoutDialog], único diálogo de cierre de la app).
class MoreTab extends StatefulWidget {
  const MoreTab({super.key, required this.items, required this.userId});

  final List<MoreItem> items;
  final String userId;

  @override
  State<MoreTab> createState() => _MoreTabState();
}

class _MoreTabState extends State<MoreTab> {
  bool _loggingOut = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      child: ContentFrame(
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final item in widget.items) ...[
                AppListTile(
                  leading: Icon(item.icon, color: scheme.secondary),
                  title: item.title,
                  subtitle: item.subtitle,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: item.onTap,
                ),
                const Divider(height: 1),
              ],
              AppListTile(
                leading: _loggingOut
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(Icons.logout, color: scheme.error),
                title: 'Cerrar sesión',
                onTap: _loggingOut
                    ? null
                    : () => ConfirmLogoutDialog.run(
                          context,
                          userId: widget.userId,
                          onStart: () => setState(() => _loggingOut = true),
                        ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cuerpo desplazable con pull-to-refresh y ancho acotado.
class ShellScrollBody extends StatelessWidget {
  const ShellScrollBody({
    super.key,
    required this.children,
    this.onRefresh,
  });

  final List<Widget> children;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final list = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: ContentFrame(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
    return onRefresh == null
        ? list
        : RefreshIndicator(
            semanticsLabel: 'Actualizar',
            onRefresh: onRefresh!,
            child: list,
          );
  }
}
