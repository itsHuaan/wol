import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

enum WolButtonVariant { primary, secondary, destructive, ghost }

enum WolButtonSize { normal, sm, lg, icon }

/// Adapts existing button calls to Flutter's Material 3 button components.
class WolButton extends StatelessWidget {
  const WolButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.variant = WolButtonVariant.primary,
    this.size = WolButtonSize.normal,
    this.isLoading = false,
    this.disabled = false,
    this.tooltip,
    this.expand = false,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final WolButtonVariant variant;
  final WolButtonSize size;
  final bool isLoading;
  final bool disabled;
  final String? tooltip;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    final colorScheme = Theme.of(context).colorScheme;
    final isDisabled = disabled || isLoading || this.onPressed == null;
    final height = switch (size) {
      WolButtonSize.normal => 40.0,
      WolButtonSize.sm => 36.0,
      WolButtonSize.lg => 48.0,
      WolButtonSize.icon => 40.0,
    };
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(OneUiRadius.control),
    );
    final buttonStyle = ButtonStyle(
      visualDensity: VisualDensity.standard,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      minimumSize: WidgetStatePropertyAll(
        Size(size == WolButtonSize.icon ? height : 64, height),
      ),
      fixedSize: size == WolButtonSize.icon
          ? WidgetStatePropertyAll(Size.square(height))
          : null,
      padding: WidgetStatePropertyAll(
        size == WolButtonSize.icon
            ? EdgeInsets.zero
            : EdgeInsets.symmetric(
                horizontal: size == WolButtonSize.sm ? 14 : 20,
              ),
      ),
      shape: WidgetStatePropertyAll(buttonShape),
      textStyle: WidgetStatePropertyAll(
        Theme.of(context).textTheme.labelLarge?.copyWith(
          fontSize: size == WolButtonSize.sm ? 13 : null,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    final foreground = switch (variant) {
      WolButtonVariant.primary => colorScheme.onPrimary,
      WolButtonVariant.secondary => colorScheme.onSecondaryContainer,
      WolButtonVariant.destructive => colorScheme.onError,
      WolButtonVariant.ghost => colors.textSecondary,
    };
    final background = switch (variant) {
      WolButtonVariant.primary => colorScheme.primary,
      WolButtonVariant.secondary => colorScheme.secondaryContainer,
      WolButtonVariant.destructive => colorScheme.error,
      WolButtonVariant.ghost => Colors.transparent,
    };

    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isLoading) ...[
          SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
          ),
          const SizedBox(width: 8),
        ],
        Flexible(child: child),
      ],
    );

    final onPressed = isDisabled ? null : this.onPressed;
    final Widget button = switch (variant) {
      WolButtonVariant.primary => FilledButton(
        onPressed: onPressed,
        style: buttonStyle,
        child: content,
      ),
      WolButtonVariant.secondary => FilledButton.tonal(
        onPressed: onPressed,
        style: buttonStyle,
        child: content,
      ),
      WolButtonVariant.destructive => FilledButton(
        onPressed: onPressed,
        style: buttonStyle.copyWith(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? colorScheme.onSurface.withValues(alpha: 0.12)
                : background,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? colorScheme.onSurface.withValues(alpha: 0.38)
                : foreground,
          ),
        ),
        child: content,
      ),
      WolButtonVariant.ghost => TextButton(
        onPressed: onPressed,
        style: buttonStyle.copyWith(
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? colorScheme.onSurface.withValues(alpha: 0.38)
                : foreground,
          ),
        ),
        child: content,
      ),
    };

    Widget result = SizedBox(
      width: expand ? double.infinity : null,
      child: IconTheme.merge(
        data: IconThemeData(color: foreground, size: 18),
        child: button,
      ),
    );
    if (tooltip != null) result = Tooltip(message: tooltip!, child: result);
    return result;
  }
}
