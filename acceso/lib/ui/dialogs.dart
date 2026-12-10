import 'package:flutter/material.dart';
import '../service/api_service.dart';
import '../service/session_service.dart';
import '../theme/app_spacing.dart';

/// Diálogo con contenido siempre desplazable (no desborda con texto grande
/// ni con teclado abierto).
class AppDialog extends StatelessWidget {
  const AppDialog({
    super.key,
    required this.title,
    required this.content,
    this.actions = const [],
  });

  final String title;
  final Widget content;
  final List<Widget> actions;

  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    required Widget content,
    List<Widget> actions = const [],
    bool barrierDismissible = true,
  }) =>
      showDialog<T>(
        context: context,
        barrierDismissible: barrierDismissible,
        builder: (_) =>
            AppDialog(title: title, content: content, actions: actions),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(title),
      scrollable: true,
      content: content,
      actionsOverflowButtonSpacing: AppSpacing.xs,
      actions: actions,
    );
  }
}

/// Hoja inferior desplazable, con SafeArea y respeto del teclado (viewInsets).
class AppBottomSheet {
  AppBottomSheet._();

  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    String? title,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: AppLayout.maxFormWidth),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) ...[
                  Semantics(
                    header: true,
                    child:
                        Text(title, style: Theme.of(ctx).textTheme.titleMedium),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                builder(ctx),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Único diálogo de cierre de sesión de la app.
class ConfirmLogoutDialog {
  ConfirmLogoutDialog._();

  /// Solo pregunta; devuelve true si el usuario confirma.
  static Future<bool> confirm(BuildContext context) async {
    final r = await AppDialog.show<bool>(
      context,
      title: '¿Cerrar sesión?',
      content: const Text('¿Estás seguro de que deseas cerrar sesión?'),
      actions: [
        Builder(
          builder: (ctx) => TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
        ),
        Builder(
          builder: (ctx) => FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cerrar sesión'),
          ),
        ),
      ],
    );
    return r == true;
  }

  /// Confirma y ejecuta la lógica actual de cierre: logout en API, fin de
  /// sesión local y regreso a la ruta raíz (login). [onStart] permite
  /// mostrar un indicador mientras se cierra. Devuelve true si cerró sesión.
  static Future<bool> run(
    BuildContext context, {
    required String userId,
    VoidCallback? onStart,
  }) async {
    if (!await confirm(context)) return false;
    if (!context.mounted) return false;
    onStart?.call();
    await ApiService().logout(userId);
    await SessionService().endSession();
    if (!context.mounted) return true;
    Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
    return true;
  }
}
