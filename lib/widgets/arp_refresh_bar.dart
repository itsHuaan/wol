import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/time_utils.dart';
import 'one_ui_components.dart';
import 'wol_button.dart';

/// Rounded One UI utility bar for refreshing the local ARP cache.
class ArpRefreshBar extends StatefulWidget {
  const ArpRefreshBar({
    super.key,
    required this.onRefresh,
    this.lastRefreshedAt,
  });

  final Future<void> Function() onRefresh;
  final DateTime? lastRefreshedAt;

  @override
  State<ArpRefreshBar> createState() => _ArpRefreshBarState();
}

class _ArpRefreshBarState extends State<ArpRefreshBar> {
  bool _isRefreshing = false;

  Future<void> _handleRefresh() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    final lastRefreshLabel = widget.lastRefreshedAt == null
        ? null
        : 'Last refreshed: ${formatFriendlyTimestamp(context, widget.lastRefreshedAt!)}';

    final actionButton = WolButton(
      variant: WolButtonVariant.secondary,
      size: WolButtonSize.sm,
      isLoading: _isRefreshing,
      tooltip: 'Refresh ARP cache',
      onPressed: _isRefreshing ? null : _handleRefresh,
      child: Text(_isRefreshing ? 'Refreshing...' : 'Refresh ARP'),
    );

    return OneUiCard(
      radius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final textContent = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Refresh ARP cache',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Update the local address cache to help wake devices on your network.',
                style: TextStyle(
                  fontSize: 12,
                  color: colors.textSecondary,
                  height: 1.35,
                ),
              ),
              if (lastRefreshLabel != null) ...[
                const SizedBox(height: 3),
                Text(
                  lastRefreshLabel,
                  style: TextStyle(fontSize: 11.5, color: colors.textTertiary),
                ),
              ],
            ],
          );

          if (constraints.maxWidth < 360) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                textContent,
                const SizedBox(height: 12),
                Align(alignment: Alignment.centerRight, child: actionButton),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.primarySoft,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.sync_rounded,
                  size: 19,
                  color: colors.primary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(child: textContent),
              const SizedBox(width: 14),
              actionButton,
            ],
          );
        },
      ),
    );
  }
}
