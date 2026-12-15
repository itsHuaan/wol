import 'package:material_ui/material_ui.dart';

import '../models/device.dart';
import '../models/discovered_device.dart';
import '../services/network_discovery_service.dart';
import '../theme/app_theme.dart';
import '../widgets/one_ui_components.dart';
import '../widgets/wol_button.dart';
import '../widgets/wol_input.dart';

/// Navigates to the dedicated Network Discovery page.
Future<void> openDiscoverPage({
  required BuildContext context,
  required Future<List<DiscoveredDevice>> Function() onScan,
  Future<List<LocalSubnetInfo>> Function()? onGetSubnets,
  List<Device> existingDevices = const [],
  required ValueChanged<DiscoveredDevice> onSelect,
  ValueChanged<OneUiNavDestination>? onNavigate,
}) async {
  await Navigator.of(context).push<void>(
    OneUiPageRoute<void>(
      builder: (_) => DiscoverPage(
        onScan: onScan,
        onGetSubnets: onGetSubnets,
        existingDevices: existingDevices,
        onSelect: onSelect,
        onNavigate: onNavigate,
      ),
    ),
  );
}

/// Dedicated Samsung One UI-inspired page for local network discovery.
class DiscoverPage extends StatefulWidget {
  const DiscoverPage({
    super.key,
    required this.onScan,
    this.onGetSubnets,
    required this.existingDevices,
    required this.onSelect,
    this.onNavigate,
  });

  final Future<List<DiscoveredDevice>> Function() onScan;
  final Future<List<LocalSubnetInfo>> Function()? onGetSubnets;
  final List<Device> existingDevices;
  final ValueChanged<DiscoveredDevice> onSelect;
  final ValueChanged<OneUiNavDestination>? onNavigate;

  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage>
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

  void _handleDestination(OneUiNavDestination destination) {
    if (destination == OneUiNavDestination.discover) return;
    if (widget.onNavigate != null) {
      widget.onNavigate!(destination);
      return;
    }
    if (destination == OneUiNavDestination.devices) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    final subnetLabel = _subnets.isNotEmpty
        ? _subnets.map((s) => '${s.subnetCidr} (${s.interfaceName})').join(', ')
        : null;

    return Scaffold(
      backgroundColor: colors.canvas,
      body: OneUiNavShell(
        currentDestination: OneUiNavDestination.discover,
        onDestinationSelected: _handleDestination,
        showMobileBottomNav: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            final isTablet = width >= OneUiBreakpoints.tablet;
            final isCompact = height < OneUiBreakpoints.shortWindow;
            final horizontalPadding = isTablet ? 32.0 : 16.0;

            return SafeArea(
              bottom: false,
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        horizontalPadding,
                        0,
                        horizontalPadding,
                        28,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: OneUiSpacing.discoverMaxWidth,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              OneUiPageHeader(
                                horizontalPadding: 4,
                                compact: isCompact,
                                showBackButton: true,
                                eyebrow: 'LOCAL NETWORK SCAN',
                                title: 'Scan Local Network',
                                subtitle: subnetLabel == null
                                    ? 'Probe active hosts on your local subnet and pre-fill device setup.'
                                    : (_isLoading
                                          ? 'Probing $subnetLabel...'
                                          : 'Subnet: $subnetLabel · ${_devices.length} reachable'),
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
                                        child: const Icon(
                                          Icons.sync_rounded,
                                          size: 16,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(_isLoading ? 'Scanning' : 'Rescan'),
                                    ],
                                  ),
                                ),
                              ),
                              _buildBody(context),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final colors = context.oneUi;

    if (_isLoading && _devices.isEmpty) {
      return OneUiCard(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: colors.primarySoft,
                shape: BoxShape.circle,
              ),
              child: RotationTransition(
                turns: _spinController,
                child: Icon(
                  Icons.radar_rounded,
                  size: 34,
                  color: colors.primary,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Scanning your local network...',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Only devices currently powered on and reachable will respond.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: colors.textSecondary,
                height: 1.4,
              ),
            ),
          ],
        ),
      );
    }

    if (_error != null) {
      return OneUiCard(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: colors.dangerSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.error_outline_rounded,
                size: 28,
                color: colors.danger,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: colors.danger, height: 1.4),
            ),
            const SizedBox(height: 18),
            WolButton(
              variant: WolButtonVariant.secondary,
              onPressed: _fetchDevices,
              child: const Text('Try Again'),
            ),
          ],
        ),
      );
    }

    if (_devices.isEmpty) {
      return OneUiCard(
        padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: colors.surfaceVariant,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.wifi_off_rounded,
                size: 28,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No online devices responded',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Text(
                'Make sure you\'re connected to the same Wi-Fi/LAN as your target computer, or add the device manually using its MAC address.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: colors.textSecondary,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final hasMissingMacs = _devices.any((d) => !d.hasMacAddress);
    final visibleDevices = _filteredDevices;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasMissingMacs) ...[
          const OneUiInfoBanner(
            message: 'OS privacy restrictions prevent reading MAC addresses on some devices. Select a host to pre-fill its subnet, then enter its MAC address.',
          ),
          const SizedBox(height: 14),
        ],
        if (_devices.length >= 5) ...[
          WolInput(
            controller: _filterController,
            placeholder: 'Filter by IP, MAC, or interface...',
            prefix: const Icon(Icons.search_rounded, size: 19),
            onChanged: (val) => setState(() => _filterQuery = val),
          ),
          const SizedBox(height: 16),
        ],
        if (visibleDevices.isEmpty)
          OneUiCard(
            padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
            child: Text(
              'No hosts match "$_filterQuery"',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: colors.textSecondary),
            ),
          )
        else ...[
          OneUiSectionHeader(
            title: 'Reachable hosts',
            subtitle:
                '${visibleDevices.length} device${visibleDevices.length == 1 ? '' : 's'} ready to add',
          ),
          OneUiGroupedCard(
            dividerIndent: 68,
            children: [
              for (final device in visibleDevices)
                _DiscoveredDeviceRow(
                  device: device,
                  alreadySaved: _isAlreadySaved(device),
                  onSelect: () {
                    Navigator.of(context).pop();
                    widget.onSelect(device);
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _DiscoveredDeviceRow extends StatelessWidget {
  const _DiscoveredDeviceRow({
    required this.device,
    required this.alreadySaved,
    required this.onSelect,
  });

  final DiscoveredDevice device;
  final bool alreadySaved;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    final macLabel = device.hasMacAddress
        ? device.macAddress!
        : 'Enter MAC manually';

    return InkWell(
      onTap: onSelect,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colors.primarySoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(Icons.dns_outlined, size: 20, color: colors.primary),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          device.ipAddress,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.mono(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      if (alreadySaved) ...[
                        const SizedBox(width: 8),
                        OneUiBadge(
                          label: 'Saved',
                          color: colors.success,
                          backgroundColor: colors.successSoft,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$macLabel · ${device.interfaceName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.mono(
                      fontSize: 12,
                      color: device.hasMacAddress
                          ? colors.textSecondary
                          : colors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            WolButton(
              variant: WolButtonVariant.secondary,
              size: WolButtonSize.sm,
              onPressed: onSelect,
              child: const Text('Select'),
            ),
          ],
        ),
      ),
    );
  }
}
