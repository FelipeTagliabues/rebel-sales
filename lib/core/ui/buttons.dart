import 'package:material_ui/material_ui.dart';

import '../theme/app_tokens.dart';

/// Ação principal da tela: dourada e, por padrão, da largura toda.
/// [busy] desabilita e mostra um indicador no lugar do ícone.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final leading = busy ? const _BusyIndicator() : _icon(icon);
    final onPressed = busy ? null : this.onPressed;
    final button = leading == null
        ? FilledButton(onPressed: onPressed, child: Text(label))
        : FilledButton.icon(
            onPressed: onPressed,
            icon: leading,
            label: Text(label),
          );
    return _expanded(expand, button);
  }
}

/// Ação de apoio: contorno neutro. [destructive] usa a cor de erro.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.expand = true,
    this.destructive = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  final bool expand;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final style = destructive
        ? OutlinedButton.styleFrom(
            foregroundColor: colors.error,
            side: BorderSide(color: colors.error),
          )
        : null;
    final leading = busy ? const _BusyIndicator() : _icon(icon);
    final onPressed = busy ? null : this.onPressed;
    final button = leading == null
        ? OutlinedButton(style: style, onPressed: onPressed, child: Text(label))
        : OutlinedButton.icon(
            style: style,
            onPressed: onPressed,
            icon: leading,
            label: Text(label),
          );
    return _expanded(expand, button);
  }
}

Widget? _icon(IconData? icon) => icon == null ? null : Icon(icon);

Widget _expanded(bool expand, Widget button) =>
    expand ? SizedBox(width: double.infinity, child: button) : button;

class _BusyIndicator extends StatelessWidget {
  const _BusyIndicator();

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: AppSizes.chipIcon,
      child: CircularProgressIndicator(
        strokeWidth: AppSizes.focusBorder,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        semanticsLabel: 'Aguarde',
      ),
    );
  }
}
