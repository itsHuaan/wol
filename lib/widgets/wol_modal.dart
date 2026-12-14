import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Shared modal dialog presentation with blurred graphite backdrop and
/// subtle scale/fade entrance transition.
Future<T?> showWolModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  String barrierLabel = 'Close dialog',
  bool barrierDismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: barrierLabel,
    barrierColor: AppColors.graphite950.withValues(alpha: 0.8),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (dialogContext, _, _) => builder(dialogContext),
    transitionBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: 4 * curved.value,
          sigmaY: 4 * curved.value,
        ),
        child: FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.95, end: 1.0).animate(curved),
            child: Transform.translate(
              offset: Offset(0, (1 - curved.value) * 10),
              child: child,
            ),
          ),
        ),
      );
    },
  );
}

/// Shared modal shell providing consistent surface, border, and width cap.
class WolModalShell extends StatelessWidget {
  const WolModalShell({
    super.key,
    required this.child,
    this.maxWidth = 460,
    this.maxHeight,
  });

  final Widget child;
  final double maxWidth;
  final double? maxHeight;

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final effectiveMaxHeight =
        maxHeight ?? (screenHeight - viewInsetsBottom - 32).clamp(240.0, 760.0);

    return Center(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + viewInsetsBottom),
        child: Material(
          color: Colors.transparent,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxWidth,
              maxHeight: effectiveMaxHeight,
            ),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.graphite900,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.graphite700),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0xAA000000),
                    blurRadius: 32,
                    offset: Offset(0, 16),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared header bar for dialogs with optional eyebrow, trailing actions, and
/// an accessible 44x44 close button.
class WolModalHeader extends StatelessWidget {
  const WolModalHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.leadingIcon,
    this.trailing,
    this.onClose,
  });

  final String title;
  final String? eyebrow;
  final IconData? leadingIcon;
  final Widget? trailing;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
      decoration: BoxDecoration(
        color: AppColors.graphite850.withValues(alpha: 0.45),
        border: const Border(
          bottom: BorderSide(color: AppColors.graphite800),
        ),
      ),
      child: Row(
        children: [
          if (leadingIcon != null) ...[
            Icon(leadingIcon, size: 20, color: AppColors.busbar400),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (eyebrow != null) ...[
                  Text(eyebrow!, style: AppTypography.eyebrow),
                  const SizedBox(height: 2),
                ],
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sans(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppColors.frost,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
          const SizedBox(width: 4),
          SizedBox(
            width: 44,
            height: 44,
            child: IconButton(
              onPressed: onClose ?? () => Navigator.of(context).pop(),
              tooltip: 'Close dialog',
              icon: const Icon(
                Icons.close,
                size: 20,
                color: AppColors.ash400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared modal footer bar using [Wrap] so action buttons never overflow on
/// narrow mobile viewports or enlarged accessibility font scales.
class WolModalFooter extends StatelessWidget {
  const WolModalFooter({
    super.key,
    required this.children,
    this.leading,
  });

  final List<Widget> children;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        color: AppColors.graphite950,
        border: Border(
          top: BorderSide(color: AppColors.graphite800),
        ),
      ),
      child: leading == null
          ? Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: children,
            )
          : Row(
              children: [
                Expanded(child: leading!),
                const SizedBox(width: 8),
                ...[
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    children[i],
                  ],
                ],
              ],
            ),
    );
  }
}
