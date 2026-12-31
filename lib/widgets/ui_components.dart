import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

import 'package:flutter_svg/flutter_svg.dart';

/// Real top-level destinations mapped from existing app workflows.
enum UiNavDestination {
  devices('Devices', Icons.devices_outlined, Icons.devices),
  settings('Settings', Icons.settings_outlined, Icons.settings);

  const UiNavDestination(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Backwards-compatible name for Flutter's Material 3 popup menu item.
typedef UiPopupMenuItem<T> = PopupMenuItem<T>;

/// Keeps the existing route API while using Flutter's platform-aware motion.
class UiPageRoute<T> extends MaterialPageRoute<T> {
  UiPageRoute({required super.builder, super.settings});
}

/// Responsive Material navigation for the existing `Devices` and `Settings`
/// destinations.
///
/// - Mobile (`< 680px`): optional bottom navigation bar for thumb reach.
/// - Tablet (`680–1023px`): compact left navigation rail.
/// - Desktop (`>= 1024px`): spacious left sidebar.
class UiNavShell extends StatelessWidget {
  const UiNavShell({
    super.key,
    required this.currentDestination,
    required this.onDestinationSelected,
    required this.child,
    this.showMobileBottomNav = true,
    this.sidebarFooter,
  });

  final UiNavDestination currentDestination;
  final ValueChanged<UiNavDestination> onDestinationSelected;
  final Widget child;
  final bool showMobileBottomNav;
  final Widget? sidebarFooter;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isTablet = constraints.maxWidth >= UiBreakpoints.tablet;
        final isDesktop = constraints.maxWidth >= UiBreakpoints.desktop;
        final showBottomBar = !isTablet && showMobileBottomNav;

        if (isTablet) {
          return Row(
            children: [
              NavigationRail(
                extended: isDesktop,
                labelType: isDesktop ? null : NavigationRailLabelType.all,
                groupAlignment: -1,
                leading: SizedBox(
                  width: isDesktop ? 232 : 80,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      isDesktop ? 12 : 10,
                      16,
                      isDesktop ? 12 : 10,
                      24,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.max,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: SvgPicture.asset(
                            'assets/icons/bell_wi_fi.svg',
                            colorFilter: ColorFilter.mode(
                              Theme.of(context).colorScheme.onPrimary,
                              BlendMode.srcIn,
                            ),
                          ),
                        ),
                        if (isDesktop) ...[
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'WOL',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  'Wake-on-LAN',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                trailing: sidebarFooter,
                trailingAtBottom: sidebarFooter != null,
                destinations: [
                  for (final destination in UiNavDestination.values)
                    NavigationRailDestination(
                      icon: Icon(destination.icon),
                      selectedIcon: Icon(destination.selectedIcon),
                      label: Text(destination.label),
                    ),
                ],
                selectedIndex: currentDestination.index,
                onDestinationSelected: (index) =>
                    onDestinationSelected(UiNavDestination.values[index]),
              ),
              const VerticalDivider(width: 1, thickness: 1),
              Expanded(child: child),
            ],
          );
        }

        return Column(
          children: [
            Expanded(
              child: showBottomBar
                  ? MediaQuery.removePadding(
                      context: context,
                      removeBottom: true,
                      child: child,
                    )
                  : child,
            ),
            if (showBottomBar)
              MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: NavigationBar(
                  selectedIndex: currentDestination.index,
                  onDestinationSelected: (index) =>
                      onDestinationSelected(UiNavDestination.values[index]),
                  destinations: [
                    for (final destination in UiNavDestination.values)
                      NavigationDestination(
                        icon: Icon(destination.icon),
                        selectedIcon: Icon(destination.selectedIcon),
                        label: destination.label,
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Top viewing-area header for secondary pages (`Add/Edit Device`,
/// `Discover`, `Settings`) with back navigation, large clear title, and
/// optional subtitle/eyebrow/trailing action.
class UiPageHeader extends StatelessWidget {
  const UiPageHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.leading,
    this.trailing,
    this.showBackButton = false,
    this.onBack,
    this.backEnabled = true,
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
  final bool backEnabled;
  final bool compact;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final colors = context.uiColors;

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
                    onPressed: backEnabled
                        ? onBack ?? () => Navigator.of(context).maybePop()
                        : null,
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

/// Pinned collapsible page header and width-constrained body. Back navigation
/// and key actions stay accessible while the content is scrolled.
class UiCollapsibleBody extends StatefulWidget {
  const UiCollapsibleBody({
    super.key,
    required this.title,
    required this.children,
    this.eyebrow,
    this.subtitle,
    this.trailing,
    this.showBackButton = false,
    this.onBack,
    this.backEnabled = true,
    this.maxWidth = UiSpacing.formMaxWidth,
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
  final bool backEnabled;
  final double maxWidth;
  final double horizontalPadding;
  final bool compact;

  @override
  State<UiCollapsibleBody> createState() => _UiCollapsibleBodyState();
}

class _UiCollapsibleBodyState extends State<UiCollapsibleBody> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.uiColors;
    final hasTopActions = widget.showBackButton || widget.trailing != null;
    final textScaler = MediaQuery.textScalerOf(context);
    final textScale = textScaler.scale(14) / 14;
    final topPadding = MediaQuery.paddingOf(context).top;
    final minBarHeight = topPadding + (hasTopActions ? 60.0 : 52.0) * textScale;
    final extraSubtitleHeight =
        (widget.subtitle != null ? 26.0 : 0.0) * textScale;
    final extraEyebrowHeight =
        (widget.eyebrow != null ? 24.0 : 0.0) * textScale;
    final baseExpanded = hasTopActions
        ? (widget.compact ? 98.0 : 104.0)
        : (widget.compact ? 64.0 : 72.0);
    final expandedBarHeight =
        topPadding +
        baseExpanded * textScale +
        extraEyebrowHeight +
        extraSubtitleHeight;
    final range = (expandedBarHeight - minBarHeight).clamp(
      1.0,
      220.0 * textScale,
    );

    return Stack(
      children: [
        SingleChildScrollView(
          controller: _scrollController,
          padding: EdgeInsets.fromLTRB(
            widget.horizontalPadding,
            expandedBarHeight + 8,
            widget.horizontalPadding,
            28 * textScale,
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
              final collapsedLeft =
                  (widget.showBackButton ? 58.0 : 4.0) * textScale;
              final titleLeft =
                  (4.0 + (collapsedLeft / textScale - 4.0) * t) * textScale;
              final collapsedBottom = (hasTopActions ? 17.0 : 14.0) * textScale;
              final expandedBottom =
                  (widget.subtitle != null ? 32.0 : 12.0) * textScale;
              final titleBottom =
                  expandedBottom + (collapsedBottom - expandedBottom) * t;
              final titleRight = widget.trailing != null
                  ? (132.0 * t + 4.0) * textScale
                  : 4.0 * textScale;
              final eyebrowBottom = textScale <= 1
                  ? titleBottom + 40.0
                  : titleBottom +
                        textScaler.scale(titleSize * 1.15) +
                        textScaler.scale(11 * 1.3) +
                        8 * textScale;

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
                                    bottom: eyebrowBottom,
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
                                    bottom: 8 * textScale,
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
                                    top: 8 * textScale,
                                    left: 0,
                                    right: 0,
                                    height: 44 * textScale,
                                    child: Row(
                                      children: [
                                        if (widget.showBackButton)
                                          _BackIconButton(
                                            onPressed: widget.backEnabled
                                                ? widget.onBack ??
                                                      () =>
                                                          Navigator.of(context)
                                                              .maybePop()
                                                : null,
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

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.uiColors;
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

/// Material card with the existing app spacing and optional tap action.
class UiCard extends StatelessWidget {
  const UiCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = UiRadius.card,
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
    final colors = context.uiColors;
    final effectiveColor = color ?? colors.surface;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: borderColor == null
          ? BorderSide.none
          : BorderSide(color: borderColor!),
    );

    return Card(
      margin: EdgeInsets.zero,
      color: effectiveColor,
      elevation: 1,
      shape: shape,
      clipBehavior: clipBehavior,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              onTap: onTap,
              customBorder: shape,
              child: Padding(padding: padding, child: child),
            ),
    );
  }
}

/// Inset grouped card container separating child rows with thin horizontal
/// dividers.
class UiGroupedCard extends StatelessWidget {
  const UiGroupedCard({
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
    final colors = context.uiColors;
    return UiCard(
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

/// Section caption placed cleanly above a [UiCard] or [UiGroupedCard].
class UiSectionHeader extends StatelessWidget {
  const UiSectionHeader({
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
    final colors = context.uiColors;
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

/// Material list tile with a comfortable touch target.
class UiListRow extends StatelessWidget {
  const UiListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leadingIcon,
    this.leadingIconColor,
    this.leadingIconBg,
    this.trailing,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 18),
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
    final colors = context.uiColors;
    return ListTile(
      leading: leadingIcon == null
          ? null
          : Icon(leadingIcon, color: leadingIconColor ?? colors.primary),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: trailing,
      onTap: onTap,
      contentPadding: padding,
      minVerticalPadding: 8,
      minTileHeight: 48,
    );
  }
}

/// Soft tonal pill badge for scope (`LAN`/`WAN`), status (`Saved`), or packet
/// metadata.
class UiBadge extends StatelessWidget {
  const UiBadge({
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
    final colors = context.uiColors;
    final fg = color ?? colors.primary;
    final bg =
        backgroundColor ?? fg.withValues(alpha: colors.isDark ? 0.16 : 0.12);

    return Chip(
      label: Text(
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
      backgroundColor: bg,
      side: BorderSide.none,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: const VisualDensity(horizontal: -2, vertical: -4),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      labelPadding: const EdgeInsets.symmetric(horizontal: 2),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(UiRadius.chip),
      ),
    );
  }
}

/// Soft tinted informational or error callout card.
class UiInfoBanner extends StatelessWidget {
  const UiInfoBanner({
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
    final colors = context.uiColors;
    final accent = isError ? colors.danger : colors.primary;
    final bg = isError ? colors.dangerSoft : colors.primarySoft;

    return Card(
      color: bg,
      elevation: 0,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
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
      ),
    );
  }
}

/// Material 3 switch with an explicit accessible label.
class UiSwitch extends StatelessWidget {
  const UiSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    required this.semanticsLabel,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        label: semanticsLabel,
        toggled: value,
        child: Switch(
          value: value,
          onChanged: onChanged,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
    );
  }
}

/// Option item for [UiSegmentedControl].
class UiSegmentOption<T> {
  const UiSegmentOption({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

/// Material 3 segmented selection control.
class UiSegmentedControl<T> extends StatelessWidget {
  const UiSegmentedControl({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final List<UiSegmentOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compactPadding = constraints.maxWidth < 300;
        return SizedBox(
          width: double.infinity,
          child: SegmentedButton<T>(
            style: ButtonStyle(
              padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: compactPadding ? 6 : 12),
              ),
            ),
            segments: [
              for (final option in options)
                ButtonSegment<T>(
                  value: option.value,
                  label: Text(
                    option.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  icon: option.icon == null
                      ? null
                      : Icon(option.icon, size: 18),
                ),
            ],
            selected: {value},
            showSelectedIcon: false,
            onSelectionChanged: enabled
                ? (selection) {
                    if (selection.isNotEmpty) onChanged(selection.first);
                  }
                : null,
          ),
        );
      },
    );
  }
}

/// Sticky bottom app bar for form and settings actions.
class UiBottomActionBar extends StatelessWidget {
  const UiBottomActionBar({
    super.key,
    required this.children,
    this.leading,
    this.maxWidth = UiSpacing.formMaxWidth,
  });

  final List<Widget> children;
  final Widget? leading;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final colors = context.uiColors;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    return Material(
      color: colors.chrome,
      surfaceTintColor: Theme.of(context).colorScheme.surfaceTint,
      elevation: 2,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            10,
            16,
            10 + (viewInsetsBottom > 0 ? 0 : 2),
          ),
          child: Center(
            heightFactor: 1.0,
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
