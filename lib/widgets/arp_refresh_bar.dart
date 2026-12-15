import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/time_utils.dart';
import 'wol_button.dart';

/// Footer action for refreshing the local ARP cache.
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

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.graphite900.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.graphite800),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Refresh ARP cache',
                  style: AppTypography.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.frost,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Update the local address cache to help wake devices on your network.',
                  style: AppTypography.sans(
                    fontSize: 11,
                    color: AppColors.ash500,
                  ),
                ),
                if (lastRefreshLabel != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    lastRefreshLabel,
                    style: AppTypography.sans(fontSize: 11, color: AppColors.ash500),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          const SizedBox(width: 12),
          actionButton,
        ],
      ),
    );
  }
}
