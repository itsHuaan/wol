import 'package:material_ui/material_ui.dart';

import '../models/device.dart';
import '../models/discovered_device.dart';
import '../services/network_discovery_service.dart';
import '../theme/app_theme.dart';
import 'one_ui_components.dart';
import 'wol_button.dart';
import 'wol_input.dart';
import 'wol_modal.dart';

Future<void> openDiscoverPage({
  required BuildContext context,
  required Future<List<DiscoveredDevice>> Function() onScan,
  Future<List<LocalSubnetInfo>> Function()? onGetSubnets,
  List<Device> existingDevices = const [],
  required ValueChanged<DiscoveredDevice> onSelect,
}) async {
  await Navigator.of(context).push<void>(
    OneUiPageRoute<void>(
      builder: (_) => _DiscoverDialog(
        onScan: onScan,
        onGetSubnets: onGetSubnets,
        existingDevices: existingDevices,
        onSelect: onSelect,
      ),
    ),
  );
}

class _DiscoverDialog extends StatefulWidget {
  const _DiscoverDialog({
    required this.onScan,
    this.onGetSubnets,
    required this.existingDevices,
    required this.onSelect,
  });

  final Future<List<DiscoveredDevice>> Function() onScan;
  final Future<List<LocalSubnetInfo>> Function()? onGetSubnets;
  final List<Device> existingDevices;
  final ValueChanged<DiscoveredDevice> onSelect;

  @override
  State<_DiscoverDialog> createState() => _DiscoverDialogState();
}

class _DiscoverDialogState extends State<_DiscoverDialog>
    with SingleTickerProviderStateMixin {
  List<DiscoveredDevice> _devices = [];
  List<LocalSubnetInfo> _subnets = [];
  bool _isLoading = false;
  String? _error;
  String _filterQuery = '';

  late final TextEditingController _filterController;
  late final AnimationController _spinController;

  @override
  void initState() {
    super.initState();
    _filterController = TextEditingController();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    );
    _fetchDevices();
  }

  @override
  void dispose() {
    _filterController.dispose();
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
      final subnetsFuture = widget.onGetSubnets != null
          ? widget.onGetSubnets!()
          : Future<List<LocalSubnetInfo>>.value(const []);
      final results = await Future.wait([widget.onScan(), subnetsFuture]);
      if (mounted) {
        setState(() {
          _devices = results[0] as List<DiscoveredDevice>;
          _subnets = results[1] as List<LocalSubnetInfo>;
        });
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

  bool _isAlreadySaved(DiscoveredDevice discovered) {
    final discMac = discovered.macAddress?.trim().toUpperCase();
    return widget.existingDevices.any((saved) {
      if (discMac != null &&
          discMac.isNotEmpty &&
          saved.macAddress.trim().toUpperCase() == discMac) {
        return true;
      }
      return saved.host.trim() == discovered.ipAddress.trim();
    });
  }

  List<DiscoveredDevice> get _filteredDevices {
    final q = _filterQuery.trim().toLowerCase();
    if (q.isEmpty) return _devices;
    return _devices.where((d) {
      return d.ipAddress.toLowerCase().contains(q) ||
          (d.macAddress?.toLowerCase().contains(q) ?? false) ||
          d.interfaceName.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final subnetLabel = _subnets.isNotEmpty
        ? _subnets.map((s) => '${s.subnetCidr} (${s.interfaceName})').join(', ')
        : null;

    return WolModalShell(
      maxWidth: 860,
      fullPage: true,
      child: Column(
        mainAxisSize: MainAxisSize.max,
        children: [
          WolModalHeader(
            eyebrow: 'LOCAL NETWORK SCAN',
            title: 'Scan Local Network',
            backButton: true,
            trailing: WolButton(
              variant: WolButtonVariant.secondary,
              size: WolButtonSize.sm,
              disabled: _isLoading,
              onPressed: _fetchDevices,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RotationTransition(
                    turns: _spinController,
                    child: const Icon(Icons.sync, size: 14),
                  ),
                  const SizedBox(width: 6),
                  Text(_isLoading ? 'Scanning' : 'Rescan'),
                ],
              ),
            ),
          ),
          if (subnetLabel != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: const BoxDecoration(
                color: AppColors.graphite950,
                border: Border(
                  bottom: BorderSide(color: AppColors.graphite800),
                ),
              ),
              child: Text(
                _isLoading
                    ? 'Probing $subnetLabel...'
                    : 'Subnet: $subnetLabel · ${_devices.length} reachable',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.mono(
                  fontSize: 11,
                  color: AppColors.ash400,
                ),
              ),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: _buildBody(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading && _devices.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RotationTransition(
              turns: _spinController,
              child: Icon(
                Icons.radar,
                size: 36,
                color: AppColors.busbar400.withValues(alpha: 0.85),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Scanning your local network...',
              style: AppTypography.sans(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppColors.frost,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Only devices currently powered on and reachable will respond.',
              textAlign: TextAlign.center,
              style: AppTypography.sans(fontSize: 12, color: AppColors.ash400),
            ),
          ],
        ),
      );
    }

    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              size: 32,
              color: AppColors.alarm400,
            ),
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: AppTypography.sans(
                fontSize: 14,
                color: AppColors.alarm400,
              ),
            ),
            const SizedBox(height: 16),
            WolButton(
              variant: WolButtonVariant.secondary,
              size: WolButtonSize.sm,
              onPressed: _fetchDevices,
              child: const Text('Try Again'),
            ),
          ],
        ),
      );
    }

    if (_devices.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.graphite800),
          color: AppColors.graphite950.withValues(alpha: 0.5),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off, size: 32, color: AppColors.ash500),
            const SizedBox(height: 14),
            Text(
              'No online devices responded',
              style: AppTypography.sans(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.frost,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Make sure you\'re connected to the same Wi-Fi/LAN as your target computer, or add the device manually using its MAC address.',
              textAlign: TextAlign.center,
              style: AppTypography.sans(
                fontSize: 12,
                color: AppColors.ash400,
                height: 1.45,
              ),
            ),
          ],
        ),
      );
    }

    final hasMissingMacs = _devices.any((d) => !d.hasMacAddress);
    final visibleDevices = _filteredDevices;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasMissingMacs) ...[
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.busbar500.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppColors.busbar500.withValues(alpha: 0.28),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline,
                  size: 16,
                  color: AppColors.busbar400,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'OS privacy restrictions prevent reading MAC addresses on some devices. Select a host to pre-fill its subnet, then enter its MAC address.',
                    style: AppTypography.sans(
                      fontSize: 12,
                      color: AppColors.ash300,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (_devices.length >= 5) ...[
          WolInput(
            controller: _filterController,
            placeholder: 'Filter by IP, MAC, or interface...',
            prefix: const Icon(Icons.search, size: 15, color: AppColors.ash500),
            onChanged: (val) => setState(() => _filterQuery = val),
          ),
          const SizedBox(height: 12),
        ],
        Flexible(
          child: visibleDevices.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'No hosts match "$_filterQuery"',
                    style: AppTypography.sans(
                      fontSize: 13,
                      color: AppColors.ash400,
                    ),
                  ),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  itemCount: visibleDevices.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final device = visibleDevices[index];
                    return _DiscoveredDeviceTile(
                      device: device,
                      alreadySaved: _isAlreadySaved(device),
                      onSelect: () {
                        Navigator.of(context).pop();
                        widget.onSelect(device);
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _DiscoveredDeviceTile extends StatefulWidget {
  const _DiscoveredDeviceTile({
    required this.device,
    required this.alreadySaved,
    required this.onSelect,
  });

  final DiscoveredDevice device;
  final bool alreadySaved;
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
        : 'Enter MAC manually';

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onSelect,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.graphite850,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _hovered
                  ? AppColors.busbar500.withValues(alpha: 0.55)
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
                  size: 18,
                  color: AppColors.busbar400,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            widget.device.ipAddress,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.mono(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: AppColors.frost,
                            ),
                          ),
                        ),
                        if (widget.alreadySaved) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.phosphor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'Saved',
                              style: AppTypography.mono(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: AppColors.phosphor,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$macLabel · ${widget.device.interfaceName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.mono(
                        fontSize: 12,
                        color: widget.device.hasMacAddress
                            ? AppColors.ash300
                            : AppColors.ash500,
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
      ),
    );
  }
}
