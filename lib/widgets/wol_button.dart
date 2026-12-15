import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

enum WolButtonVariant { primary, secondary, destructive, ghost }

enum WolButtonSize { normal, sm, lg, icon }

/// Pill-shaped One UI button preserving the existing [WolButton] contract.
class WolButton extends StatefulWidget {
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
  State<WolButton> createState() => _WolButtonState();
}

class _WolButtonState extends State<WolButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    final isDisabled =
        widget.disabled || widget.isLoading || widget.onPressed == null;

    final (bg, hoverBg, fg, border) = switch (widget.variant) {
      WolButtonVariant.primary => (
          colors.primary,
          colors.isDark ? const Color(0xFF569FFF) : const Color(0xFF0070E0),
          colors.onPrimary,
          null,
        ),
      WolButtonVariant.secondary => (
          colors.surfaceVariant,
          colors.isDark ? const Color(0xFF2E2E35) : const Color(0xFFDFE2E8),
          colors.textPrimary,
          null,
        ),
      WolButtonVariant.destructive => (
          colors.danger,
          colors.isDark ? const Color(0xFFFF7274) : const Color(0xFFC42B2E),
          Colors.white,
          null,
        ),
      WolButtonVariant.ghost => (
          Colors.transparent,
          colors.surfaceVariant.withValues(alpha: 0.75),
          colors.textSecondary,
          null,
        ),
    };

    final (height, width, padding, fontSize) = switch (widget.size) {
      WolButtonSize.normal => (
          44.0,
          null,
          const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          14.0,
        ),
      WolButtonSize.sm => (
          36.0,
          null,
          const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          13.0,
        ),
      WolButtonSize.lg => (
          52.0,
          null,
          const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
          15.0,
        ),
      WolButtonSize.icon => (
          44.0,
          44.0,
          EdgeInsets.zero,
          14.0,
        ),
    };

    final effectiveBg = _hovered && !isDisabled ? hoverBg : bg;
    final effectiveFg =
        widget.variant == WolButtonVariant.ghost && _hovered && !isDisabled
            ? colors.textPrimary
            : fg;
    final fontWeight = widget.variant == WolButtonVariant.primary ||
            widget.variant == WolButtonVariant.destructive
        ? FontWeight.w600
        : FontWeight.w500;

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(OneUiRadius.pill),
      side: border ?? BorderSide.none,
    );

    Widget button = MouseRegion(
      cursor: isDisabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: isDisabled ? 0.5 : 1.0,
        child: SizedBox(
          height: height,
          width: widget.expand ? double.infinity : width,
          child: Material(
            color: effectiveBg,
            shape: shape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              customBorder: shape,
              onTap: isDisabled ? null : widget.onPressed,
              child: Padding(
                padding: padding,
                child: DefaultTextStyle.merge(
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: fontWeight,
                    color: effectiveFg,
                  ),
                  child: IconTheme.merge(
                    data: IconThemeData(color: effectiveFg, size: 18),
                    child: Row(
                      mainAxisSize:
                          widget.expand ? MainAxisSize.max : MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (widget.isLoading) ...[
                          SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: effectiveFg,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Flexible(child: widget.child),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.tooltip != null) {
      button = Tooltip(message: widget.tooltip!, child: button);
    }

    return Semantics(
      button: true,
      enabled: !isDisabled,
      label: widget.tooltip,
      child: button,
    );
  }
}
