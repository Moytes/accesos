import 'package:flutter/material.dart';

Widget _label(String text) => Text(text,
    textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis);

/// Botón principal (FilledButton, alto mínimo 48 por el tema).
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Muestra progreso y deshabilita el botón.
  final bool loading;

  /// Ocupa todo el ancho disponible.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final cb = loading ? null : onPressed;
    final Widget button = loading
        ? FilledButton.icon(
            onPressed: cb,
            icon: const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2)),
            label: _label(label),
          )
        : (icon != null
            ? FilledButton.icon(
                onPressed: cb, icon: Icon(icon), label: _label(label))
            : FilledButton(onPressed: cb, child: _label(label)));
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// Botón secundario (OutlinedButton, alto mínimo 48 por el tema).
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final Widget button = icon != null
        ? OutlinedButton.icon(
            onPressed: onPressed, icon: Icon(icon), label: _label(label))
        : OutlinedButton(onPressed: onPressed, child: _label(label));
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}
