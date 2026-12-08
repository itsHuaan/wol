import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../models/app_settings.dart';
import '../models/device.dart';
import '../repositories/device_repository.dart';
import '../repositories/settings_repository.dart';
import '../services/network_discovery_service.dart';
import '../services/wol_service.dart';
import '../theme/app_theme.dart';
import '../widgets/arp_refresh_bar.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/device_card.dart';
import '../widgets/device_form_modal.dart';
import '../widgets/discover_modal.dart';
import '../widgets/mobile_wake_view.dart';
import '../widgets/settings_modal.dart';
import '../widgets/toast_overlay.dart';
import '../widgets/wol_button.dart';

/// Replicates MainLayout.jsx + Dashboard.jsx with native Dart networking
/// and local persistence (no external backend API or auth wall).
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.deviceRepository,
    required this.settingsRepository,
    required this.wolService,
    required this.discoveryService,
    required this.toastController,
  });

  final DeviceRepository deviceRepository;
  final SettingsRepository settingsRepository;
  final WolService wolService;
  final NetworkDiscoveryService discoveryService;
  final ToastController toastController;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with TickerProviderStateMixin {
  List<Device> _devices = [];
  AppSettings _settings = const AppSettings();
  bool _isLoading = true;

  late final AnimationController _skeletonPulseController;

  @override
  void initState() {
    super.initState();
    _skeletonPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _loadInitialData();
  }

  @override
  void dispose() {
    _skeletonPulseController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    _skeletonPulseController.repeat(reverse: true);
    try {
      final results = await Future.wait([
        widget.deviceRepository.loadDevices(),
        widget.settingsRepository.loadSettings(),
      ]);
      if (!mounted) return;
      setState(() {
        _devices = results[0] as List<Device>;
        _settings = results[1] as AppSettings;
      });
    } catch (_) {
      if (mounted) {
        widget.toastController.error('Failed to load devices');
      }
    } finally {
      if (mounted) {
        _skeletonPulseController.stop();
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _refreshDevices() async {
    try {
      final loaded = await widget.deviceRepository.loadDevices();
      if (mounted) setState(() => _devices = loaded);
    } catch (_) {
      if (mounted) widget.toastController.error('Failed to load devices');
    }
  }

  Future<bool> _handleWakeDevice(Device device) async {
    try {
      if (_settings.syncArpWithWake) {
        try {
          await widget.discoveryService.refreshArpCache();
        } catch (_) {
          // Local neighbor probing is best-effort; do not block wake packet.
        }
      }

      final result = await widget.wolService.wakeDevice(
        device,
        settings: _settings,
      );
      if (mounted) {
        widget.toastController.success(
          'Magic packet sent to ${device.name} '
          '(${result.resolvedAddress}:${result.port}) — power state unverified',
        );
      }
      return true;
    } catch (e) {
      if (mounted) {
        widget.toastController.error(
          e.toString().isNotEmpty ? e.toString() : 'Failed to wake ${device.name}',
        );
      }
      return false;
    }
  }

  Future<void> _handleRefreshArpFooter() async {
    try {
      final found = await widget.discoveryService.refreshArpCache();
      final updated = _settings.copyWith(lastArpRefresh: DateTime.now());
      await widget.settingsRepository.saveSettings(updated);
      if (mounted) {
        setState(() => _settings = updated);
        widget.toastController.success(
          'Local network scan refreshed (${found.length} host${found.length == 1 ? '' : 's'} seen)',
        );
      }
    } catch (_) {
      if (mounted) {
        widget.toastController.error(
          'Failed to refresh local network cache.',
          duration: const Duration(seconds: 6),
        );
      }
    }
  }

  Future<void> _openAddModal({String? prefillMac, String? prefillHost}) async {
    await showDeviceFormModal(
      context: context,
      prefillMacAddress: prefillMac,
      prefillHost: prefillHost,
      settings: _settings,
      onError: widget.toastController.error,
      onSubmit: (data) async {
        await widget.deviceRepository.addDevice(
          name: data.name,
          macAddress: data.macAddress,
          host: data.host,
          port: data.port,
          internalPort: data.internalPort,
          packetCount: data.packetCount,
          wakeMode: data.wakeMode,
        );
        widget.toastController.success('Device added');
        await _refreshDevices();
      },
    );
  }

  Future<void> _openEditModal(Device device) async {
    await showDeviceFormModal(
      context: context,
      initialDevice: device,
      settings: _settings,
      onError: widget.toastController.error,
      onSubmit: (data) async {
        await widget.deviceRepository.updateDevice(
          device.copyWith(
            name: data.name,
            macAddress: data.macAddress,
            host: data.host,
            port: data.port,
            internalPort: data.internalPort,
            clearInternalPort: data.internalPort == null,
            packetCount: data.packetCount,
            wakeMode: data.wakeMode,
          ),
        );
        widget.toastController.success('Device updated');
        await _refreshDevices();
      },
    );
  }

  Future<void> _confirmDeleteDevice(Device device) async {
    final confirmed = await showWolConfirmDialog(
      context: context,
      title: 'Delete Device',
      message: 'Remove "${device.name}" from the panel? This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed) return;

    try {
      await widget.deviceRepository.deleteDevice(device.id);
      if (mounted) {
        setState(() {
          _devices = _devices.where((d) => d.id != device.id).toList();
        });
        widget.toastController.success('Device deleted');
      }
    } catch (e) {
      if (mounted) {
        widget.toastController.error('Failed to delete device');
      }
    }
  }

  Future<void> _openDiscoverModal() async {
    await showDiscoverModal(
      context: context,
      onScan: () => widget.discoveryService.discoverDevices(activeProbe: true),
      onSelect: (discovered) {
        _openAddModal(
          prefillMac: discovered.macAddress ?? '',
          prefillHost: discovered.ipAddress,
        );
      },
    );
  }

  Future<void> _openSettingsModal() async {
    await showSettingsModal(
      context: context,
      initialSettings: _settings,
      onSave: (updated) async {
        await widget.settingsRepository.saveSettings(updated);
        if (mounted) {
          setState(() => _settings = updated);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isSm = width >= 640;
    final isMd = width >= 768;
    final isLg = width >= 1024;
    final isXl = width >= 1280;

    final headerHorizontalPadding = isLg ? 48.0 : (isMd ? 32.0 : 16.0);
    final mainHorizontalPadding = isMd ? 32.0 : 16.0;

    return Scaffold(
      backgroundColor: AppColors.graphite950,
      body: Column(
        children: [
          // Sticky Header matching MainLayout.jsx
          ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(
                height: 56,
                width: double.infinity,
                padding: EdgeInsets.symmetric(horizontal: headerHorizontalPadding),
                decoration: BoxDecoration(
                  color: AppColors.graphite950.withValues(alpha: 0.85),
                  border: const Border(
                    bottom: BorderSide(color: AppColors.graphite800),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: AppColors.busbar500,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Icon(
                            Icons.wifi,
                            size: 16,
                            color: AppColors.graphite950,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'WOL',
                          style: AppTypography.sans(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.96, // 0.14em
                            color: AppColors.frost,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(
                      width: 32,
                      height: 32,
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        tooltip: 'Settings',
                        onPressed: _openSettingsModal,
                        icon: const Icon(
                          Icons.settings_outlined,
                          size: 16,
                          color: AppColors.ash400,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Main Content + Footer
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1536),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: mainHorizontalPadding,
                          vertical: 32,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildSectionHeader(isSm: isSm, isMd: isMd),
                            SizedBox(height: isMd ? 24 : 20),
                            _buildBody(
                              isMd: isMd,
                              isLg: isLg,
                              isXl: isXl,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (!_settings.syncArpWithWake)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1536),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            mainHorizontalPadding,
                            0,
                            mainHorizontalPadding,
                            24,
                          ),
                          child: ArpRefreshBar(
                            onRefresh: _handleRefreshArpFooter,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({required bool isSm, required bool isMd}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('DEVICES', style: AppTypography.eyebrow),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    _isLoading ? '—' : '${_devices.length}',
                    style: AppTypography.sans(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: AppColors.frost,
                      height: 1.0,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'registered',
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.sans(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: AppColors.ash500,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            WolButton(
              variant: WolButtonVariant.secondary,
              size: isSm ? WolButtonSize.normal : WolButtonSize.icon,
              tooltip: 'Discover Devices',
              onPressed: _openDiscoverModal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.search, size: 16),
                  if (isSm) ...[
                    const SizedBox(width: 8),
                    const Text('Discover Devices'),
                  ],
                ],
              ),
            ),
            SizedBox(width: isSm ? 12 : 8),
            WolButton(
              variant: WolButtonVariant.primary,
              size: isSm ? WolButtonSize.normal : WolButtonSize.icon,
              tooltip: 'Register Device',
              onPressed: () => _openAddModal(),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.add, size: 16),
                  if (isSm) ...[
                    const SizedBox(width: 8),
                    const Text('Register Device'),
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBody({
    required bool isMd,
    required bool isLg,
    required bool isXl,
  }) {
    if (_isLoading) {
      final cols = isXl ? 4 : (isLg ? 3 : (isMd ? 2 : 1));
      return AnimatedBuilder(
        animation: _skeletonPulseController,
        builder: (context, _) {
          final opacity = 0.45 + 0.35 * _skeletonPulseController.value;
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              mainAxisExtent: 96,
            ),
            itemCount: 4,
            itemBuilder: (_, _) => Opacity(
              opacity: opacity,
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.graphite850.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.graphite800),
                ),
              ),
            ),
          );
        },
      );
    }

    if (_devices.isEmpty) {
      return CustomPaint(
        painter: _DashedBorderPainter(
          color: AppColors.graphite700,
          radius: 12,
        ),
        child: Container(
          padding: const EdgeInsets.all(48),
          decoration: BoxDecoration(
            color: AppColors.graphite900.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.graphite850,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.graphite800),
                ),
                child: const Icon(
                  Icons.signal_cellular_alt,
                  size: 32,
                  color: AppColors.ash500,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'No devices on the rail',
                style: AppTypography.sans(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.frost,
                ),
              ),
              const SizedBox(height: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 384),
                child: Text(
                  'Register a machine to send wake packets to it from anywhere on your network.',
                  textAlign: TextAlign.center,
                  style: AppTypography.sans(
                    fontSize: 14,
                    color: AppColors.ash400,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              WolButton(
                variant: WolButtonVariant.secondary,
                onPressed: () => _openAddModal(),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add, size: 16),
                    SizedBox(width: 8),
                    Text('Register First Device'),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (!isMd) {
      return MobileWakeView(
        devices: _devices,
        onWake: _handleWakeDevice,
        onEdit: _openEditModal,
        onDelete: _confirmDeleteDevice,
      );
    }

    final cols = isXl ? 4 : (isLg ? 3 : 2);
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        mainAxisExtent: 224,
      ),
      itemCount: _devices.length,
      itemBuilder: (context, index) {
        final device = _devices[index];
        return _StaggeredGridItem(
          key: ValueKey(device.id),
          index: index,
          child: DeviceCard(
            device: device,
            onWake: _handleWakeDevice,
            onEdit: () => _openEditModal(device),
            onDelete: () => _confirmDeleteDevice(device),
            onCopyMac: () =>
                widget.toastController.success('MAC copied to clipboard'),
          ),
        );
      },
    );
  }
}

class _StaggeredGridItem extends StatelessWidget {
  const _StaggeredGridItem({
    super.key,
    required this.index,
    required this.child,
  });

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final delayMs = (index * 50).clamp(0, 300);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 200 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, value, childWidget) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset((1 - value) * -10, 0),
            child: childWidget,
          ),
        );
      },
      child: child,
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    const dashWidth = 6.0;
    const dashSpace = 4.0;

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + dashWidth).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
