import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

class WolInput extends StatefulWidget {
  const WolInput({
    super.key,
    this.controller,
    this.label,
    this.placeholder,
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
  });

  final TextEditingController? controller;
  final String? label;
  final String? placeholder;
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
    final hasError = widget.error != null && widget.error!.isNotEmpty;
    final useMono = widget.monospace || widget.obscureText;

    final borderColor = hasError
        ? AppColors.alarm500
        : _hasFocus
            ? AppColors.busbar500.withValues(alpha: 0.6)
            : AppColors.graphite700;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.label != null) ...[
          Text(
            widget.label!.toUpperCase(),
            style: AppTypography.eyebrow,
          ),
          const SizedBox(height: 6),
        ],
        AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.graphite900.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor),
            boxShadow: _hasFocus
                ? [
                    BoxShadow(
                      color: (hasError ? AppColors.alarm500 : AppColors.busbar500)
                          .withValues(alpha: 0.25),
                      blurRadius: 0,
                      spreadRadius: 2,
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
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
                  style: useMono
                      ? AppTypography.mono(fontSize: 14, color: AppColors.frost)
                      : AppTypography.sans(fontSize: 14, color: AppColors.frost),
                  decoration: InputDecoration(
                    isDense: true,
                    counterText: '',
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    hintText: widget.placeholder,
                    hintStyle: useMono
                        ? AppTypography.mono(
                            fontSize: 14,
                            color: AppColors.ash500,
                          )
                        : AppTypography.sans(
                            fontSize: 14,
                            color: AppColors.ash500,
                          ),
                  ),
                ),
              ),
              if (widget.obscureText)
                IconButton(
                  onPressed: () => setState(() => _showPassword = !_showPassword),
                  tooltip: _showPassword ? 'Hide password' : 'Show password',
                  icon: Icon(
                    _showPassword ? Icons.visibility_off : Icons.visibility,
                    size: 16,
                    color: AppColors.ash500,
                  ),
                ),
            ],
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 4),
          Text(
            widget.error!,
            style: AppTypography.mono(fontSize: 12, color: AppColors.alarm400),
          ),
        ],
      ],
    );
  }
}
