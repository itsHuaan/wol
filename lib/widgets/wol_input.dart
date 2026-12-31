import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Adapts existing form calls to Flutter's Material 3 text field.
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
    this.autocorrect = false,
    this.enableSuggestions = false,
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
  final bool autocorrect;
  final bool enableSuggestions;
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
  bool _showPassword = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.uiColors;
    final useMono = widget.monospace || widget.obscureText;
    final suffixChildren = <Widget>[
      if (widget.suffix != null) widget.suffix!,
      if (widget.obscureText)
        IconButton(
          onPressed: widget.enabled
              ? () => setState(() => _showPassword = !_showPassword)
              : null,
          tooltip: _showPassword ? 'Hide password' : 'Show password',
          icon: Icon(
            _showPassword
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
          ),
        ),
    ];

    return TextField(
      controller: widget.controller,
      enabled: widget.enabled,
      autofocus: widget.autofocus,
      obscureText: widget.obscureText && !_showPassword,
      autocorrect: widget.autocorrect,
      enableSuggestions: widget.enableSuggestions,
      keyboardType: widget.keyboardType,
      inputFormatters: widget.inputFormatters,
      maxLength: widget.maxLength,
      onChanged: widget.onChanged,
      textInputAction: widget.textInputAction,
      onSubmitted: widget.onSubmitted,
      textAlignVertical: TextAlignVertical.center,
      style: useMono
          ? AppTypography.mono(fontSize: 14, color: colors.textPrimary)
          : Theme.of(context).textTheme.bodyLarge,
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.placeholder,
        helperText: widget.error == null ? widget.helperText : null,
        errorText: widget.error,
        counterText: '',
        prefixIcon: widget.prefix,
        suffixIcon: suffixChildren.isEmpty
            ? null
            : suffixChildren.length == 1
            ? suffixChildren.single
            : Row(mainAxisSize: MainAxisSize.min, children: suffixChildren),
        hintStyle: TextStyle(color: colors.textTertiary),
      ),
    );
  }
}
