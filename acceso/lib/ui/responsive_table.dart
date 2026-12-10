import 'package:flutter/material.dart';
import '../theme/app_spacing.dart';
import 'window_size_class.dart';

/// Columna de [ResponsiveTable]. La primera columna se ancla en modo tabla.
class ResponsiveColumn<R> {
  const ResponsiveColumn({
    required this.label,
    required this.cell,
    this.width = 96,
    this.headerBuilder,
  });

  /// Encabezado personalizado (p. ej. fecha tocable); por defecto, [label].
  final WidgetBuilder? headerBuilder;

  final String label;
  final Widget Function(BuildContext context, R row) cell;
  final double width;
}

/// Tabla adaptativa. Requiere altura acotada (úsala en Expanded / body).
/// - compact (<600): lista de tarjetas (primera columna = título).
/// - medium+: tabla con la primera columna anclada y desplazamiento horizontal;
///   el desplazamiento vertical de ambas mitades va sincronizado.
/// - [readOnly]: ignora [onCellTap] (p. ej. Tutor).
class ResponsiveTable<R> extends StatefulWidget {
  const ResponsiveTable({
    super.key,
    required this.columns,
    required this.rows,
    this.readOnly = false,
    this.onCellTap,
    this.firstColumnWidth = 160,
  }) : assert(columns.length > 0);

  final List<ResponsiveColumn<R>> columns;
  final List<R> rows;
  final bool readOnly;
  final void Function(R row, int columnIndex)? onCellTap;
  final double firstColumnWidth;

  @override
  State<ResponsiveTable<R>> createState() => _ResponsiveTableState<R>();
}

class _ResponsiveTableState<R> extends State<ResponsiveTable<R>> {
  final ScrollController _left = ScrollController();
  final ScrollController _right = ScrollController();
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _left.addListener(() => _sync(_left, _right));
    _right.addListener(() => _sync(_right, _left));
  }

  void _sync(ScrollController from, ScrollController to) {
    if (_syncing || !from.hasClients || !to.hasClients) return;
    if (to.offset == from.offset) return;
    _syncing = true;
    final max = to.position.maxScrollExtent;
    to.jumpTo(from.offset.clamp(0.0, max));
    _syncing = false;
  }

  @override
  void dispose() {
    _left.dispose();
    _right.dispose();
    super.dispose();
  }

  bool get _interactive => !widget.readOnly && widget.onCellTap != null;

  @override
  Widget build(BuildContext context) {
    return WindowSizeClass.of(context).isCompact
        ? _buildCards(context)
        : _buildTable(context);
  }

  // ── compact: tarjetas ──────────────────────────────────────────────────
  Widget _buildCards(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return ListView.separated(
      key: const ValueKey('responsive-table-cards'),
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: widget.rows.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, i) {
        final row = widget.rows[i];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DefaultTextStyle.merge(
                  style: t.titleMedium,
                  child: widget.columns.first.cell(context, row),
                ),
                for (var c = 1; c < widget.columns.length; c++)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: _cardLine(context, row, c),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _cardLine(BuildContext context, R row, int c) {
    final col = widget.columns[c];
    final line = Row(
      children: [
        Expanded(
          flex: 2,
          child: Text(col.label,
              style: Theme.of(context).textTheme.bodySmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
        ),
        Expanded(
          flex: 3,
          child: Align(
              alignment: Alignment.centerLeft, child: col.cell(context, row)),
        ),
      ],
    );
    if (!_interactive) return line;
    return InkWell(
      onTap: () => widget.onCellTap!(row, c),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Align(alignment: Alignment.centerLeft, child: line),
      ),
    );
  }

  // ── medium+: tabla con primera columna anclada ─────────────────────────
  Widget _buildTable(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final rowH = (scaler.scale(14) * 2 * 1.4 + 16).clamp(56.0, 160.0);
    final headerH = rowH;
    final cols = widget.columns;
    final restW = cols.skip(1).fold<double>(0, (s, c) => s + c.width);
    final scheme = Theme.of(context).colorScheme;
    final border = BorderSide(color: scheme.outlineVariant);

    Widget cell(BuildContext context, R row, int c, double w) {
      final content = SizedBox(
        width: w,
        height: rowH,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Align(
            alignment: Alignment.centerLeft,
            child: widget.columns[c].cell(context, row),
          ),
        ),
      );
      if (!_interactive) return content;
      return InkWell(onTap: () => widget.onCellTap!(row, c), child: content);
    }

    Widget head(ResponsiveColumn<R> col, double w) => SizedBox(
          width: w,
          height: headerH,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Align(
              alignment: Alignment.centerLeft,
              child: col.headerBuilder != null
                  ? col.headerBuilder!(context)
                  : Text(col.label,
                      style: Theme.of(context).textTheme.labelLarge,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
            ),
          ),
        );

    final firstW = widget.firstColumnWidth;
    return Semantics(
      container: true,
      label: widget.readOnly ? 'Tabla de solo lectura' : 'Tabla',
      child: Row(
        key: const ValueKey('responsive-table-grid'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Columna anclada
          DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              border: Border(right: border),
            ),
            child: SizedBox(
              width: firstW,
              child: Column(
                children: [
                  Container(
                    color: scheme.surfaceContainer,
                    child: head(cols.first, firstW),
                  ),
                  Expanded(
                    child: ListView.builder(
                      controller: _left,
                      itemExtent: rowH,
                      itemCount: widget.rows.length,
                      itemBuilder: (c, i) => DecoratedBox(
                        decoration:
                            BoxDecoration(border: Border(bottom: border)),
                        child: cell(c, widget.rows[i], 0, firstW),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Resto de columnas
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: restW,
                child: Column(
                  children: [
                    Container(
                      color: scheme.surfaceContainer,
                      child: Row(children: [
                        for (var c = 1; c < cols.length; c++)
                          head(cols[c], cols[c].width),
                      ]),
                    ),
                    Expanded(
                      child: ListView.builder(
                        controller: _right,
                        itemExtent: rowH,
                        itemCount: widget.rows.length,
                        itemBuilder: (ctx, i) => DecoratedBox(
                          decoration:
                              BoxDecoration(border: Border(bottom: border)),
                          child: Row(children: [
                            for (var c = 1; c < cols.length; c++)
                              cell(ctx, widget.rows[i], c, cols[c].width),
                          ]),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
