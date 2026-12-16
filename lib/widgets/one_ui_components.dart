import 'dart:ui' show SemanticsRole;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Real top-level destinations mapped from existing app workflows.
enum OneUiNavDestination {
  devices('Devices', Icons.devices_outlined, Icons.devices),
  settings('Settings', Icons.settings_outlined, Icons.settings);

  const OneUiNavDestination(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Popup menu row with a rounded hover and focus surface.
class OneUiPopupMenuItem<T> extends PopupMenuItem<T> {
  const OneUiPopupMenuItem({
    super.key,
    super.value,
    super.onTap,
    super.enabled,
    super.height,
    super.padding,
    super.textStyle,
    super.labelTextStyle,
    super.mouseCursor,
    required super.child,
  });

  @override
  PopupMenuItemState<T, PopupMenuItem<T>> createState() =>
      _OneUiPopupMenuItemState<T>();
}

class _OneUiPopupMenuItemState<T>
    extends PopupMenuItemState<T, PopupMenuItem<T>> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final padding =
        widget.padding ??
        EdgeInsets.symmetric(horizontal: theme.useMaterial3 ? 12 : 16);
    return MergeSemantics(
      child: Semantics(
        role: SemanticsRole.menuItem,
        button: true,
        enabled: widget.enabled,
        child: InkWell(
          borderRadius: const BorderRadius.all(Radius.circular(12)),
          onTap: widget.enabled ? handleTap : null,
          canRequestFocus: widget.enabled,
          mouseCursor: widget.mouseCursor,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: widget.height),
            child: Padding(padding: padding, child: widget.child),
          ),
        ),
      ),
    );
  }
}

/// Restrained One UI-inspired route transition: subtle slide+fade on narrow
/// screens, calm fade on wider desktop/tablet screens.
class OneUiPageRoute<T> extends PageRouteBuilder<T> {
  OneUiPageRoute({required WidgetBuilder builder, super.settings})
    : super(
        transitionDuration: const Duration(milliseconds: 240),
        reverseTransitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (context, _, _) => builder(context),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          if (MediaQuery.disableAnimationsOf(context)) return child;

          final width = MediaQuery.sizeOf(context).width;
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );

          if (width >= OneUiBreakpoints.tablet) {
            return FadeTransition(opacity: curved, child: child);
          }

          final offset = Tween<Offset>(
            begin: const Offset(0.06, 0),
            end: Offset.zero,
          ).animate(curved);

          return FadeTransition(
            opacity: curved,
            child: SlideTransition(position: offset, child: child),
          );
        },
      );
}

/// Responsive navigation chrome hosting the existing destinations
/// (`Devices`, `Settings`) without inventing artificial routes.
///
/// - Mobile (`< 680px`): optional bottom navigation bar for thumb reach.
/// - Tablet (`680–1023px`): compact left navigation rail.
/// - Desktop (`>= 1024px`): spacious left sidebar.
class OneUiNavShell extends StatelessWidget {
  const OneUiNavShell({
    super.key,
    required this.currentDestination,
    required this.onDestinationSelected,
    required this.child,
    this.showMobileBottomNav = true,
    this.sidebarFooter,
  });

  final OneUiNavDestination currentDestination;
  final ValueChanged<OneUiNavDestination> onDestinationSelected;
  final Widget child;
  final bool showMobileBottomNav;
  final Widget? sidebarFooter;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final isTablet = width >= OneUiBreakpoints.tablet;
        final isDesktop = width >= OneUiBreakpoints.desktop;
        final showBottomBar =
            !isTablet &&
            showMobileBottomNav &&
            height >= OneUiBreakpoints.ultraShortWindow;

        if (isDesktop) {
          return Row(
            children: [
              _OneUiSidebar(
                currentDestination: currentDestination,
                onDestinationSelected: onDestinationSelected,
                footer: sidebarFooter,
              ),
              Expanded(child: child),
            ],
          );
        }

        if (isTablet) {
          return Row(
            children: [
              _OneUiRail(
                currentDestination: currentDestination,
                onDestinationSelected: onDestinationSelected,
              ),
              Expanded(child: child),
            ],
          );
        }

        return Column(
          children: [
            Expanded(child: child),
            if (showBottomBar)
              _OneUiBottomNavBar(
                currentDestination: currentDestination,
                onDestinationSelected: onDestinationSelected,
              ),
          ],
        );
      },
    );
  }
}

class _OneUiBrandMark extends StatelessWidget {
  const _OneUiBrandMark({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    final mark = Container(
      width: compact ? 36 : 38,
      height: compact ? 36 : 38,
      decoration: BoxDecoration(
        color: colors.primary,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(Icons.power_settings_new, size: 20, color: colors.onPrimary),
    );

    if (compact) return mark;

    return Row(
      children: [
        mark,
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'WOL',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                  color: colors.textPrimary,
                ),
              ),
              Text(
                'Wake-on-LAN',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: colors.textTertiary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OneUiSidebar extends StatelessWidget {
  const _OneUiSidebar({
    required this.currentDestination,
    required this.onDestinationSelected,
    this.footer,
  });

  final OneUiNavDestination currentDestination;
  final ValueChanged<OneUiNavDestination> onDestinationSelected;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    return Container(
      width: 228,
      decoration: BoxDecoration(
        color: colors.chrome,
        border: Border(right: BorderSide(color: colors.divider)),
      ),
      child: SafeArea(
        right: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 22, 14, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10),
                child: _OneUiBrandMark(),
              ),
              const SizedBox(height: 28),
              for (final dest in OneUiNavDestination.values) ...[
                _SidebarNavTile(
                  destination: dest,
                  selected: dest == currentDestination,
                  onTap: () => onDestinationSelected(dest),
                ),
                const SizedBox(height: 4),
              ],
              const Spacer(),
              ?footer,
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarNavTile extends StatelessWidget {
  const _SidebarNavTile({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final OneUiNavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: Material(
        color: selected ? colors.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(OneUiRadius.pill),
        child: InkWell(
          borderRadius: BorderRadius.circular(OneUiRadius.pill),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(
                  selected ? destination.selectedIcon : destination.icon,
                  size: 21,
                  color: selected ? colors.primary : colors.textSecondary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    destination.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? colors.primary : colors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OneUiRail extends StatelessWidget {
  const _OneUiRail({
    required this.currentDestination,
    required this.onDestinationSelected,
  });

  final OneUiNavDestination currentDestination;
  final ValueChanged<OneUiNavDestination> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    return Container(
      width: 82,
      decoration: BoxDecoration(
        color: colors.chrome,
        border: Border(right: BorderSide(color: colors.divider)),
      ),
      child: SafeArea(
        right: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
          child: Column(
            children: [
              const _OneUiBrandMark(compact: true),
              const SizedBox(height: 24),
              for (final dest in OneUiNavDestination.values) ...[
                _CompactNavItem(
                  destination: dest,
                  selected: dest == currentDestination,
                  onTap: () => onDestinationSelected(dest),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _OneUiBottomNavBar extends StatelessWidget {
  const _OneUiBottomNavBar({
    required this.currentDestination,
    required this.onDestinationSelected,
  });

  final OneUiNavDestination currentDestination;
  final ValueChanged<OneUiNavDestination> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    return Container(
      decoration: BoxDecoration(
        color: colors.chrome,
        border: Border(top: BorderSide(color: colors.divider)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: [
              for (final dest in OneUiNavDestination.values)
                Expanded(
                  child: _CompactNavItem(
                    destination: dest,
                    selected: dest == currentDestination,
                    onTap: () => onDestinationSelected(dest),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactNavItem extends StatelessWidget {
  const _CompactNavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final OneUiNavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    final activeColor = selected ? colors.primary : colors.textSecondary;

    return Tooltip(
      message: destination.label,
      waitDuration: const Duration(milliseconds: 500),
      child: Semantics(
        button: true,
        selected: selected,
        label: destination.label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? colors.primarySoft : Colors.transparent,
                      borderRadius: BorderRadius.circular(OneUiRadius.pill),
                    ),
                    child: Icon(
                      selected ? destination.selectedIcon : destination.icon,
                      size: 21,
                      color: activeColor,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    destination.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: activeColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Top viewing-area header for dedicated One UI pages (`Add/Edit Device`,
/// `Discover`, `Settings`) with back navigation, large clear title, and
/// optional subtitle/eyebrow/trailing action.
class OneUiPageHeader extends StatelessWidget {
  const OneUiPageHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.leading,
    this.trailing,
    this.showBackButton = false,
    this.onBack,
    this.compact = false,
    this.horizontalPadding = 20,
  });

  final String title;
  final String? eyebrow;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final bool showBackButton;
  final VoidCallback? onBack;
  final bool compact;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        compact ? 8 : 14,
        horizontalPadding,
        compact ? 10 : 18,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showBackButton || leading != null || trailing != null) ...[
            Row(
              children: [
                if (showBackButton)
                  _BackIconButton(
                    onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                  ),
                if (leading != null) ...[
                  if (showBackButton) const SizedBox(width: 8),
                  leading!,
                ],
                const Spacer(),
                ?trailing,
              ],
            ),
            SizedBox(height: compact ? 6 : 12),
          ],
          if (eyebrow != null) ...[
            Text(
              eyebrow!,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.7,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 4),
          ],
          Text(
            title,
            style: AppTypography.pageTitle(context, compact: compact),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              style: TextStyle(
                fontSize: 14,
                color: colors.textSecondary,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Pinned collapsible One UI viewing-area header + width-constrained scrollable
/// body so back navigation and key actions stay accessible while scrolled.
class OneUiCollapsibleBody extends StatefulWidget {
  const OneUiCollapsibleBody({
    super.key,
    required this.title,
    required this.children,
    this.eyebrow,
    this.subtitle,
    this.trailing,
    this.showBackButton = false,
    this.onBack,
    this.maxWidth = OneUiSpacing.formMaxWidth,
    this.horizontalPadding = 16,
    this.compact = false,
  });

  final String title;
  final List<Widget> children;
  final String? eyebrow;
  final String? subtitle;
  final Widget? trailing;
  final bool showBackButton;
  final VoidCallback? onBack;
  final double maxWidth;
  final double horizontalPadding;
  final bool compact;

  @override
  State<OneUiCollapsibleBody> createState() => _OneUiCollapsibleBodyState();
}

class _OneUiCollapsibleBodyState extends State<OneUiCollapsibleBody> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    final hasTopActions = widget.showBackButton || widget.trailing != null;
    final topPadding = MediaQuery.paddingOf(context).top;
    final minBarHeight = topPadding + (hasTopActions ? 60.0 : 52.0);
    final extraSubtitleHeight = widget.subtitle != null ? 26.0 : 0.0;
    final extraEyebrowHeight = widget.eyebrow != null ? 24.0 : 0.0;
    final baseExpanded = hasTopActions
        ? (widget.compact ? 98.0 : 104.0)
        : (widget.compact ? 64.0 : 72.0);
    final expandedBarHeight =
        topPadding + baseExpanded + extraEyebrowHeight + extraSubtitleHeight;
    final range = (expandedBarHeight - minBarHeight).clamp(1.0, 220.0);

    return Stack(
      children: [
        SingleChildScrollView(
          controller: _scrollController,
          padding: EdgeInsets.fromLTRB(
            widget.horizontalPadding,
            expandedBarHeight + 8,
            widget.horizontalPadding,
            28,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: widget.maxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: widget.children,
              ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: AnimatedBuilder(
            animation: _scrollController,
            builder: (context, _) {
              final offset = _scrollController.hasClients
                  ? _scrollController.offset.clamp(0.0, range)
                  : 0.0;
              final t = (offset / range).clamp(0.0, 1.0);
              final currentHeight =
                  expandedBarHeight - (expandedBarHeight - minBarHeight) * t;
              final fadeMeta = (1.0 - (t * 2.1)).clamp(0.0, 1.0);
              final titleSize = widget.compact
                  ? (24.0 - (5.0 * t))
                  : (30.0 - (11.0 * t));
              final collapsedLeft = widget.showBackButton ? 58.0 : 4.0;
              final titleLeft = 4.0 + (collapsedLeft - 4.0) * t;
              final collapsedBottom = hasTopActions ? 17.0 : 14.0;
              final expandedBottom = widget.subtitle != null ? 32.0 : 12.0;
              final titleBottom =
                  expandedBottom + (collapsedBottom - expandedBottom) * t;
              final titleRight = widget.trailing != null
                  ? 132.0 * t + 4.0
                  : 4.0;

              return SizedBox(
                height: currentHeight,
                child: MetaData(
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    decoration: BoxDecoration(
                      color: colors.canvas,
                      border: Border(
                        bottom: BorderSide(
                          color: colors.divider.withValues(
                            alpha: t > 0.85 ? 1 : 0,
                          ),
                        ),
                      ),
                    ),
                    child: SafeArea(
                      bottom: false,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: widget.maxWidth,
                          ),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: widget.horizontalPadding,
                            ),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (widget.eyebrow != null && fadeMeta > 0.02)
                                  Positioned(
                                    left: 4,
                                    right: 4,
                                    bottom: titleBottom + 40,
                                    child: Opacity(
                                      opacity: fadeMeta,
                                      child: Text(
                                        widget.eyebrow!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 0.7,
                                          color: colors.primary,
                                        ),
                                      ),
                                    ),
                                  ),
                                Positioned(
                                  left: titleLeft,
                                  right: titleRight,
                                  bottom: titleBottom,
                                  child: Text(
                                    widget.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: titleSize,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: -0.5 + (0.3 * t),
                                      color: colors.textPrimary,
                                      height: 1.15,
                                    ),
                                  ),
                                ),
                                if (widget.subtitle != null && fadeMeta > 0.02)
                                  Positioned(
                                    left: 4,
                                    right: 4,
                                    bottom: 8,
                                    child: Opacity(
                                      opacity: fadeMeta,
                                      child: Text(
                                        widget.subtitle!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          color: colors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                if (hasTopActions)
                                  Positioned(
                                    top: 8,
                                    left: 0,
                                    right: 0,
                                    height: 44,
                                    child: Row(
                                      children: [
                                        if (widget.showBackButton)
                                          _BackIconButton(
                                            onPressed:
                                                widget.onBack ??
                                                () =>
                                                    Navigator.of(context)
                                                        .maybePop(),
                                          ),
                                        const Spacer(),
                                        ?widget.trailing,
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _BackIconButton extends StatelessWidget {
  const _BackIconButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    return IconButton(
      tooltip: 'Back',
      onPressed: onPressed,
      style: IconButton.styleFrom(
        minimumSize: const Size(44, 44),
        backgroundColor: colors.surfaceVariant.withValues(alpha: 0.7),
        foregroundColor: colors.textPrimary,
      ),
      icon: const Icon(Icons.arrow_back_rounded, size: 22),
    );
  }
}

/// Primary One UI rounded surface card (`24px` radius).
class OneUiCard extends StatelessWidget {
  const OneUiCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = OneUiRadius.card,
    this.color,
    this.borderColor,
    this.onTap,
    this.clipBehavior = Clip.antiAlias,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    final effectiveColor = color ?? colors.surface;
    final effectiveBorder =
        borderColor ?? (colors.isDark ? colors.border : Colors.transparent);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: effectiveBorder),
    );

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: colors.cardShadow,
      ),
      child: Material(
        color: effectiveColor,
        shape: shape,
        clipBehavior: clipBehavior,
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : InkWell(
                onTap: onTap,
                customBorder: shape,
                child: Padding(padding: padding, child: child),
              ),
      ),
    );
  }
}

/// Inset grouped One UI container separating child rows with thin horizontal
/// dividers.
class OneUiGroupedCard extends StatelessWidget {
  const OneUiGroupedCard({
    super.key,
    required this.children,
    this.dividerIndent = 18,
    this.padding = EdgeInsets.zero,
  });

  final List<Widget> children;
  final double dividerIndent;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    return OneUiCard(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: dividerIndent,
                endIndent: dividerIndent,
                color: colors.divider,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Section caption placed cleanly above a [OneUiCard] or [OneUiGroupedCard].
class OneUiSectionHeader extends StatelessWidget {
  const OneUiSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(8, 0, 8, 8),
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: AppTypography.sectionLabel(context)),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.textTertiary,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        ],
      ),
    );
  }
}

/// Comfortable One UI list row with >= 56px touch target.
class OneUiListRow extends StatelessWidget {
  const OneUiListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leadingIcon,
    this.leadingIconColor,
    this.leadingIconBg,
    this.trailing,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
  });

  final String title;
  final String? subtitle;
  final IconData? leadingIcon;
  final Color? leadingIconColor;
  final Color? leadingIconBg;
  final Widget? trailing;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    final content = Padding(
      padding: padding,
      child: Row(
        children: [
          if (leadingIcon != null) ...[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: leadingIconBg ?? colors.primarySoft,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                leadingIcon,
                size: 20,
                color: leadingIconColor ?? colors.primary,
              ),
            ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: colors.textPrimary,
                    height: 1.3,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 13,
                      color: colors.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        ],
      ),
    );

    if (onTap == null) return content;
    return InkWell(onTap: onTap, child: content);
  }
}

/// Soft tonal pill badge for scope (`LAN`/`WAN`), status (`Saved`), or packet
/// metadata.
class OneUiBadge extends StatelessWidget {
  const OneUiBadge({
    super.key,
    required this.label,
    this.color,
    this.backgroundColor,
    this.monospace = false,
  });

  final String label;
  final Color? color;
  final Color? backgroundColor;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    final fg = color ?? colors.primary;
    final bg =
        backgroundColor ?? fg.withValues(alpha: colors.isDark ? 0.16 : 0.12);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(OneUiRadius.pill),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: monospace
            ? AppTypography.mono(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: fg,
              )
            : TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}

/// Soft tinted informational or error callout card.
class OneUiInfoBanner extends StatelessWidget {
  const OneUiInfoBanner({
    super.key,
    required this.message,
    this.icon = Icons.info_outline_rounded,
    this.isError = false,
  });

  final String message;
  final IconData icon;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    final accent = isError ? colors.danger : colors.primary;
    final bg = isError ? colors.dangerSoft : colors.primarySoft;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(OneUiRadius.control),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 13,
                color: isError ? colors.danger : colors.textPrimary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Authentic One UI pill toggle switch with semantic state.
class OneUiSwitch extends StatelessWidget {
  const OneUiSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    required this.semanticsLabel,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    return Semantics(
      toggled: value,
      label: semanticsLabel,
      child: GestureDetector(
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          width: 48,
          height: 28,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: value ? colors.primary : colors.switchTrackOff,
            borderRadius: BorderRadius.circular(OneUiRadius.pill),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: colors.switchThumb,
                shape: BoxShape.circle,
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 3,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Option item for [OneUiSegmentedControl].
class OneUiSegmentOption<T> {
  const OneUiSegmentOption({
    required this.value,
    required this.label,
    this.icon,
  });

  final T value;
  final String label;
  final IconData? icon;
}

/// Smooth animated pill segmented control matching One UI profile selectors.
class OneUiSegmentedControl<T> extends StatelessWidget {
  const OneUiSegmentedControl({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final List<OneUiSegmentOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surfaceVariant,
        borderRadius: BorderRadius.circular(OneUiRadius.pill),
      ),
      child: Row(
        children: [
          for (final option in options)
            Expanded(
              child: _SegmentItem(
                label: option.label,
                icon: option.icon,
                selected: option.value == value,
                enabled: enabled,
                onTap: enabled ? () => onChanged(option.value) : null,
              ),
            ),
        ],
      ),
    );
  }
}

class _SegmentItem extends StatelessWidget {
  const _SegmentItem({
    required this.label,
    this.icon,
    required this.selected,
    required this.enabled,
    this.onTap,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(OneUiRadius.pill),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? colors.surfaceElevated : Colors.transparent,
              borderRadius: BorderRadius.circular(OneUiRadius.pill),
              boxShadow: selected && !colors.isDark
                  ? [
                      BoxShadow(
                        color: colors.shadow,
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 16,
                    color: selected ? colors.primary : colors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? colors.primary : colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Sticky thumb-reachable bottom action bar for form and settings pages.
class OneUiBottomActionBar extends StatelessWidget {
  const OneUiBottomActionBar({
    super.key,
    required this.children,
    this.leading,
    this.maxWidth = OneUiSpacing.formMaxWidth,
  });

  final List<Widget> children;
  final Widget? leading;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.chrome,
        border: Border(top: BorderSide(color: colors.divider)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            12 + (viewInsetsBottom > 0 ? 0 : 2),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (leading != null && constraints.maxWidth >= 420) {
                    return Row(
                      children: [
                        Expanded(child: leading!),
                        const SizedBox(width: 12),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          alignment: WrapAlignment.end,
                          children: children,
                        ),
                      ],
                    );
                  }
                  if (leading == null &&
                      constraints.maxWidth < 400 &&
                      children.length == 2) {
                    return Row(
                      children: [
                        Expanded(child: children[0]),
                        const SizedBox(width: 10),
                        Expanded(child: children[1]),
                      ],
                    );
                  }
                  return SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 8,
                      children: children,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
