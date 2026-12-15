import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Lightweight One UI dialog presentation with calm dimmed backdrop and
/// restrained scale/fade transition for confirmation and update prompts.
Future<T?> showWolModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  String barrierLabel = 'Close dialog',
  bool barrierDismissible = true,
}) {
  final colors = context.oneUi;
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: barrierLabel,
    barrierColor: colors.backdrop,
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (dialogContext, _, _) => builder(dialogContext),
    transitionBuilder: (context, animation, _, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Shared One UI dialog surface container (`28px` radius, width-constrained).
class WolModalShell extends StatelessWidget {
  const WolModalShell({
    super.key,
    required this.child,
    this.maxWidth = 460,
    this.maxHeight,
    this.fullPage = false,
  });

  final Widget child;
  final double maxWidth;
  final double? maxHeight;
  final bool fullPage;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    if (fullPage) {
      final isWide = MediaQuery.sizeOf(context).width > maxWidth;
      return Scaffold(
        backgroundColor: colors.canvas,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final pageWidth = constraints.maxWidth > maxWidth
                  ? maxWidth
                  : constraints.maxWidth;
              return Center(
                child: SizedBox(
                  width: pageWidth,
                  height: constraints.maxHeight,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: isWide ? 20 : 0),
                    child: Material(
                      color: colors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          isWide ? OneUiRadius.panel : 0,
                        ),
                        side: isWide
                            ? BorderSide(color: colors.border)
                            : BorderSide.none,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: child,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
    }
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
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(OneUiRadius.dialog),
                border: colors.isDark ? Border.all(color: colors.border) : null,
                boxShadow: colors.floatingShadow,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(OneUiRadius.dialog),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared dialog header bar with One UI spacing and 44x44 close action.
class WolModalHeader extends StatelessWidget {
  const WolModalHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.leadingIcon,
    this.trailing,
    this.onClose,
    this.backButton = false,
  });

  final String title;
  final String? eyebrow;
  final IconData? leadingIcon;
  final Widget? trailing;
  final VoidCallback? onClose;
  final bool backButton;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 14, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (backButton)
            SizedBox(
              width: 44,
              height: 44,
              child: IconButton(
                onPressed: onClose ?? () => Navigator.of(context).maybePop(),
                tooltip: 'Back',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 44,
                  height: 44,
                ),
                style: IconButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  maximumSize: const Size(44, 44),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(OneUiRadius.control),
                  ),
                  hoverColor: Colors.transparent,
                  focusColor: Colors.transparent,
                ),
                icon: Icon(
                  Icons.arrow_back_rounded,
                  size: 21,
                  color: colors.textSecondary,
                ),
              ),
            ),
          if (!backButton && leadingIcon != null) ...[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: colors.primarySoft,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(leadingIcon, size: 20, color: colors.primary),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (eyebrow != null) ...[
                  Text(
                    eyebrow!,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(height: 3),
                ],
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          if (!backButton)
            SizedBox(
              width: 44,
              height: 44,
              child: IconButton(
                onPressed: onClose ?? () => Navigator.of(context).pop(),
                tooltip: 'Close dialog',
                icon: Icon(
                  Icons.close_rounded,
                  size: 20,
                  color: colors.textSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Shared dialog footer bar using [Wrap] so action buttons stay comfortable
/// across mobile viewports and larger text scales.
class WolModalFooter extends StatelessWidget {
  const WolModalFooter({
    super.key,
    required this.children,
    this.leading,
    this.transparent = false,
  });

  final List<Widget> children;
  final Widget? leading;
  final bool transparent;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 20),
      decoration: transparent
          ? null
          : BoxDecoration(
              color: colors.surfaceElevated,
              border: Border(top: BorderSide(color: colors.divider)),
            ),
      child: leading == null
          ? Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: children,
            )
          : Row(
              children: [
                Expanded(child: leading!),
                const SizedBox(width: 8),
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  children[i],
                ],
              ],
            ),
    );
  }
}
