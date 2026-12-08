import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../models/discovered_device.dart';
import '../theme/app_theme.dart';
import 'wol_button.dart';

/// Replicates docs/wol-client/src/components/features/DiscoverModal.jsx
/// using native Dart network discovery (no backend ARP endpoint).
Future<void> showDiscoverModal({
  required BuildContext context,
  required Future<List<DiscoveredDevice>> Function() onScan,
  required ValueChanged<DiscoveredDevice> onSelect,
}) async {
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close dialog',
    barrierColor: AppColors.graphite950.withValues(alpha: 0.8),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (_, _, _) => _DiscoverDialog(
      onScan: onScan,
      onSelect: onSelect,
    ),
    transitionBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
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

class _DiscoverDialog extends StatefulWidget {
  const _DiscoverDialog({
    required this.onScan,
    required this.onSelect,
  });

  final Future<List<DiscoveredDevice>> Function() onScan;
  final ValueChanged<DiscoveredDevice> onSelect;

  @override
  State<_DiscoverDialog> createState() => _DiscoverDialogState();
}

class _DiscoverDialogState extends State<_DiscoverDialog>
    with SingleTickerProviderStateMixin {
  List<DiscoveredDevice> _devices = [];
  bool _isLoading = false;
  String? _error;
  late final AnimationController _spinController;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    );
    _fetchDevices();
  }

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  Future<void> _fetchDevices() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    _spinController.repeat();

    try {
      final result = await widget.onScan();
      if (mounted) {
        setState(() => _devices = result);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) {
        _spinController.stop();
        _spinController.reset();
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.8;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Material(
          color: Colors.transparent,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 672, maxHeight: maxHeight),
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
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.graphite850.withValues(alpha: 0.4),
                        border: const Border(
                          bottom: BorderSide(color: AppColors.graphite800),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('NETWORK', style: AppTypography.eyebrow),
                              SizedBox(height: 2),
                              Text(
                                'Discover Devices',
                                style: TextStyle(
                                  fontFamily: AppTypography.sansFamily,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.frost,
                                  height: 1.25,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              GestureDetector(
                                onTap: _isLoading ? null : _fetchDevices,
                                child: AnimatedOpacity(
                                  duration: const Duration(milliseconds: 150),
                                  opacity: _isLoading ? 0.5 : 1.0,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.graphite850,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: AppColors.graphite700,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        RotationTransition(
                                          turns: _spinController,
                                          child: const Icon(
                                            Icons.sync,
                                            size: 14,
                                            color: AppColors.ash300,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Refresh',
                                          style: AppTypography.mono(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.ash300,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                onPressed: () => Navigator.of(context).pop(),
                                tooltip: 'Close dialog',
                                icon: const Icon(
                                  Icons.close,
                                  size: 20,
                                  color: AppColors.ash500,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Body
                    Flexible(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: _buildBody(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading && _devices.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RotationTransition(
              turns: _spinController,
              child: Icon(
                Icons.sync,
                size: 32,
                color: AppColors.busbar500.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Scanning network...',
              style: AppTypography.sans(fontSize: 14, color: AppColors.ash400),
            ),
          ],
        ),
      );
    }

    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              size: 32,
              color: AppColors.alarm400,
            ),
            const SizedBox(height: 16),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: AppTypography.sans(fontSize: 14, color: AppColors.alarm400),
            ),
          ],
        ),
      );
    }

    if (_devices.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: AppColors.graphite700,
            style: BorderStyle.solid,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.dns_outlined, size: 32, color: AppColors.ash500),
            const SizedBox(height: 16),
            Text(
              'No devices found in ARP cache.',
              style: AppTypography.sans(fontSize: 14, color: AppColors.ash400),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      itemCount: _devices.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final device = _devices[index];
        return _DiscoveredDeviceTile(
          device: device,
          onSelect: () {
            Navigator.of(context).pop();
            widget.onSelect(device);
          },
        );
      },
    );
  }
}

class _DiscoveredDeviceTile extends StatefulWidget {
  const _DiscoveredDeviceTile({
    required this.device,
    required this.onSelect,
  });

  final DiscoveredDevice device;
  final VoidCallback onSelect;

  @override
  State<_DiscoveredDeviceTile> createState() => _DiscoveredDeviceTileState();
}

class _DiscoveredDeviceTileState extends State<_DiscoveredDeviceTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final macLabel = widget.device.hasMacAddress
        ? widget.device.macAddress!
        : 'MAC unavailable (OS restricted)';

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.graphite850,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: _hovered
                ? AppColors.busbar500.withValues(alpha: 0.5)
                : AppColors.graphite800,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.graphite900,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.graphite700),
              ),
              child: const Icon(
                Icons.dns_outlined,
                size: 20,
                color: AppColors.ash400,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.device.ipAddress,
                    style: AppTypography.mono(
                      fontSize: 14,
                      color: AppColors.frost,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$macLabel · Interface: ${widget.device.interfaceName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.mono(
                      fontSize: 12,
                      color: AppColors.ash500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            WolButton(
              variant: WolButtonVariant.secondary,
              size: WolButtonSize.sm,
              onPressed: widget.onSelect,
              child: const Text('Select'),
            ),
          ],
        ),
      ),
    );
  }
}
