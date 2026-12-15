import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Rounded tonal One UI text field preserving the existing [WolInput] contract.
class WolInput extends StatefulWidget {
  const WolInput({
    super.key,
    this.controller,
    this.label,
    this.placeholder,
    this.helperText,
    this.error,
    this.obscureText = false,
    this.monospace = false,
    this.keyboardType,
    this.inputFormatters,
    this.maxLength,
    this.enabled = true,
    this.onChanged,
    this.textInputAction,
    this.onSubmitted,
    this.autofocus = false,
    this.prefix,
    this.suffix,
  });

  final TextEditingController? controller;
  final String? label;
  final String? placeholder;
  final String? helperText;
  final String? error;
  final bool obscureText;
  final bool monospace;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLength;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final Widget? prefix;
  final Widget? suffix;

  @override
  State<WolInput> createState() => _WolInputState();
}

class _WolInputState extends State<WolInput> {
  final FocusNode _focusNode = FocusNode();
  bool _hasFocus = false;
  bool _showPassword = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (mounted) {
        setState(() => _hasFocus = _focusNode.hasFocus);
      }
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    final hasError = widget.error != null && widget.error!.isNotEmpty;
    final useMono = widget.monospace || widget.obscureText;

    final borderColor = hasError
        ? colors.danger
        : _hasFocus
            ? colors.primary
            : Colors.transparent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.label != null) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              widget.label!,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: hasError ? colors.danger : colors.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 6),
        ],
        AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(
            color: colors.surfaceVariant.withValues(
              alpha: colors.isDark ? 0.85 : 0.8,
            ),
            borderRadius: BorderRadius.circular(OneUiRadius.input),
            border: Border.all(
              color: borderColor,
              width: hasError || _hasFocus ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              if (widget.prefix != null) ...[
                const SizedBox(width: 12),
                IconTheme.merge(
                  data: IconThemeData(color: colors.textTertiary, size: 18),
                  child: widget.prefix!,
                ),
              ],
              Expanded(
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focusNode,
                  enabled: widget.enabled,
                  autofocus: widget.autofocus,
                  obscureText: widget.obscureText && !_showPassword,
                  keyboardType: widget.keyboardType,
                  inputFormatters: widget.inputFormatters,
                  maxLength: widget.maxLength,
                  onChanged: widget.onChanged,
                  textInputAction: widget.textInputAction,
                  onSubmitted: widget.onSubmitted,
                  textAlignVertical: TextAlignVertical.center,
                  style: useMono
                      ? AppTypography.mono(
                          fontSize: 14,
                          color: colors.textPrimary,
                        )
                      : TextStyle(
                          fontSize: 15,
                          color: colors.textPrimary,
                        ),
                  decoration: InputDecoration(
                    isDense: true,
                    counterText: '',
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: widget.prefix != null ? 10 : 14,
                      vertical: 13,
                    ),
                    hintText: widget.placeholder,
                    hintStyle: useMono
                        ? AppTypography.mono(
                            fontSize: 14,
                            color: colors.textTertiary,
                          )
                        : TextStyle(
                            fontSize: 14,
                            color: colors.textTertiary,
                          ),
                  ),
                ),
              ),
              if (widget.suffix != null) widget.suffix!,
              if (widget.obscureText)
                IconButton(
                  onPressed: () =>
                      setState(() => _showPassword = !_showPassword),
                  tooltip: _showPassword ? 'Hide password' : 'Show password',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 44,
                    height: 44,
                  ),
                  icon: Icon(
                    _showPassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 19,
                    color: colors.textSecondary,
                  ),
                ),
            ],
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 5),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              widget.error!,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: colors.danger,
              ),
            ),
          ),
        ] else if (widget.helperText != null &&
            widget.helperText!.isNotEmpty) ...[
          const SizedBox(height: 5),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              widget.helperText!,
              style: TextStyle(
                fontSize: 12,
                color: colors.textTertiary,
                height: 1.35,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
