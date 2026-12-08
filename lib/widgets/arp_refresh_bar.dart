import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Replicates docs/wol-client/src/components/features/ArpRefresh.jsx.
class ArpRefreshBar extends StatefulWidget {
  const ArpRefreshBar({
    super.key,
    required this.onRefresh,
  });

  final Future<void> Function() onRefresh;

  @override
  State<ArpRefreshBar> createState() => _ArpRefreshBarState();
}

class _ArpRefreshBarState extends State<ArpRefreshBar>
    with SingleTickerProviderStateMixin {
  bool _isRefreshing = false;
  bool _hovered = false;
  late final AnimationController _spinController;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    );
  }

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    _spinController.repeat();
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) {
        _spinController.stop();
        _spinController.reset();
        setState(() => _isRefreshing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 640;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.graphite900.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.graphite800),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                RotationTransition(
                  turns: _spinController,
                  child: Icon(
                    Icons.sync,
                    size: 16,
                    color: _isRefreshing ? AppColors.busbar500 : AppColors.ash500,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: AppTypography.mono(
                        fontSize: 12,
                        color: AppColors.ash400,
                      ),
                      children: [
                        const TextSpan(text: 'arp cache '),
                        if (isWide) ...[
                          const TextSpan(
                            text: '· ',
                            style: TextStyle(color: AppColors.graphite600),
                          ),
                          const TextSpan(text: 'refresh if devices fail to wake'),
                        ] else
                          const TextSpan(text: 'troubleshoot wake'),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Semantics(
            button: true,
            label: 'Refresh ARP cache',
            child: MouseRegion(
              cursor: _isRefreshing
                  ? SystemMouseCursors.basic
                  : SystemMouseCursors.click,
              onEnter: (_) => setState(() => _hovered = true),
              onExit: (_) => setState(() => _hovered = false),
              child: GestureDetector(
                onTap: _isRefreshing ? null : _handleRefresh,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 150),
                  opacity: _isRefreshing ? 0.5 : 1.0,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _hovered && !_isRefreshing
                          ? AppColors.busbar500
                          : AppColors.graphite850,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: _hovered && !_isRefreshing
                            ? AppColors.busbar500
                            : AppColors.busbar500.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      _isRefreshing ? 'REFRESHING' : 'REFRESH',
                      style: AppTypography.mono(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.9,
                        color: _hovered && !_isRefreshing
                            ? AppColors.graphite950
                            : AppColors.busbar500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
