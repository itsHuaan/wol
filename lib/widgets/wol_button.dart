import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

enum WolButtonVariant { primary, secondary, destructive, ghost }

enum WolButtonSize { normal, sm, lg, icon }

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
    final isDisabled = widget.disabled || widget.isLoading || widget.onPressed == null;

    final (bg, hoverBg, fg, hoverFg, border) = switch (widget.variant) {
      WolButtonVariant.primary => (
          AppColors.busbar500,
          AppColors.busbar400,
          AppColors.graphite950,
          AppColors.graphite950,
          null,
        ),
      WolButtonVariant.secondary => (
          AppColors.graphite800,
          AppColors.graphite700,
          AppColors.frost,
          AppColors.frost,
          Border.all(color: AppColors.graphite700),
        ),
      WolButtonVariant.destructive => (
          AppColors.alarm500,
          AppColors.alarm400,
          Colors.white,
          Colors.white,
          null,
        ),
      WolButtonVariant.ghost => (
          Colors.transparent,
          AppColors.graphite800,
          AppColors.ash300,
          AppColors.frost,
          null,
        ),
    };

    final (height, width, padding, radius, fontSize) = switch (widget.size) {
      WolButtonSize.normal => (
          40.0,
          null,
          const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          8.0,
          14.0,
        ),
      WolButtonSize.sm => (
          32.0,
          null,
          const EdgeInsets.symmetric(horizontal: 12),
          6.0,
          12.0,
        ),
      WolButtonSize.lg => (
          48.0,
          null,
          const EdgeInsets.symmetric(horizontal: 32),
          8.0,
          14.0,
        ),
      WolButtonSize.icon => (
          40.0,
          40.0,
          EdgeInsets.zero,
          8.0,
          14.0,
        ),
    };

    final effectiveBg = _hovered && !isDisabled ? hoverBg : bg;
    final effectiveFg = _hovered && !isDisabled ? hoverFg : fg;
    final fontWeight = widget.variant == WolButtonVariant.primary
        ? FontWeight.w600
        : FontWeight.w500;

    Widget button = MouseRegion(
      cursor: isDisabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: isDisabled ? null : widget.onPressed,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: isDisabled ? 0.5 : 1.0,
          child: SizedBox(
            height: height,
            width: widget.expand ? double.infinity : width,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: padding,
              decoration: BoxDecoration(
                color: effectiveBg,
                borderRadius: BorderRadius.circular(radius),
                border: border,
              ),
              child: DefaultTextStyle.merge(
                style: AppTypography.sans(
                  fontSize: fontSize,
                  fontWeight: fontWeight,
                  color: effectiveFg,
                ),
                child: IconTheme.merge(
                  data: IconThemeData(color: effectiveFg, size: 16),
                  child: Row(
                    mainAxisSize:
                        widget.expand ? MainAxisSize.max : MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (widget.isLoading) ...[
                        SizedBox(
                          width: 14,
                          height: 14,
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
