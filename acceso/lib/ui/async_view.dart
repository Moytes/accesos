import 'package:flutter/material.dart';
import '../service/api_result.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../widgets/common_widgets.dart';

/// Pinta un [ApiResult] con sus 4 estados: carga (skeleton), vacío, error con
/// "Reintentar" y datos (con aviso "desde caché" si aplica).
///
/// - `result == null` => cargando.
/// - Requiere altura acotada (úsalo como `body` o dentro de `Expanded`).
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.result,
    required this.builder,
    this.onRetry,
    this.isEmpty,
    this.emptyIcon = Icons.inbox_outlined,
    this.emptyTitle = 'Sin información por mostrar',
    this.emptyMessage,
    this.emptyActionLabel,
    this.onEmptyAction,
    this.skeletonRows = 5,
  });

  final ApiResult<T>? result;
  final Widget Function(BuildContext context, T data) builder;
  final VoidCallback? onRetry;

  /// Criterio de vacío; por defecto: nulo, o colección/mapa sin elementos.
  final bool Function(T data)? isEmpty;
  final IconData emptyIcon;
  final String emptyTitle;
  final String? emptyMessage;
  final String? emptyActionLabel;
  final VoidCallback? onEmptyAction;
  final int skeletonRows;

  static bool _defaultEmpty(Object? d) {
    if (d == null) return true;
    if (d is Iterable) return d.isEmpty;
    if (d is Map) return d.isEmpty;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final r = result;
    if (r == null) return _Skeleton(rows: skeletonRows);

    if (!r.isSuccess) {
      return StateMessageView(
        icon: r.networkError ? Icons.cloud_off_rounded : Icons.error_outline,
        title: 'No se pudo cargar',
        message: r.userMessage,
        isError: true,
        titleColor: AppColors.primaryDark,
        onRetry: onRetry,
      );
    }

    final data = r.data;
    final empty = data == null
        ? true
        : (isEmpty != null ? isEmpty!(data) : _defaultEmpty(data));
    if (empty) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              StateMessageView(
                icon: emptyIcon,
                title: emptyTitle,
                message: emptyMessage,
              ),
              if (emptyActionLabel != null && onEmptyAction != null)
                FilledButton(
                    onPressed: onEmptyAction, child: Text(emptyActionLabel!)),
            ],
          ),
        ),
      );
    }

    final body = builder(context, data as T);
    if (!r.fromCache) return body;
    return Column(
      children: [
        CacheNoticeBar(
          text: r.message?.isNotEmpty == true
              ? r.message!
              : 'Sin conexión: mostrando datos guardados en el dispositivo.',
        ),
        Expanded(child: body),
      ],
    );
  }
}

/// Marcador de carga con bloques grises (sin animación infinita).
class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.rows});
  final int rows;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHigh;
    Widget block(double h, {double? w}) => Container(
          height: h,
          width: w,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
        );
    return Semantics(
      label: 'Cargando',
      liveRegion: true,
      child: ExcludeSemantics(
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            for (var i = 0; i < rows; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: Row(
                  children: [
                    block(40, w: 40),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          block(14),
                          const SizedBox(height: AppSpacing.xs),
                          FractionallySizedBox(
                              widthFactor: 0.6, child: block(12)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
