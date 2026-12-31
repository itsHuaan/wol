import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

Future<bool> showWolConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  bool destructive = false,
}) async {
  final colorScheme = Theme.of(context).colorScheme;
  final result = await showDialog<bool>(
    context: context,
    barrierLabel: 'Dismiss dialog',
    barrierColor: context.uiColors.backdrop,
    builder: (dialogContext) => AlertDialog(
      icon: Icon(
        destructive ? Icons.delete_outline_rounded : Icons.help_outline_rounded,
        color: destructive ? colorScheme.error : colorScheme.primary,
      ),
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: colorScheme.error,
                  foregroundColor: colorScheme.onError,
                )
              : null,
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result == true;
}
