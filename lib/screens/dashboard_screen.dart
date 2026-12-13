import 'dart:ui';
import 'dart:io' show Platform;

import 'package:material_ui/material_ui.dart';

import '../models/app_settings.dart';
import '../models/device.dart';
import '../repositories/device_repository.dart';
import '../repositories/settings_repository.dart';
import '../services/network_discovery_service.dart';
import '../services/app_update_service.dart';
import '../services/wol_service.dart';
import '../theme/app_theme.dart';
import '../widgets/arp_refresh_bar.dart';
import '../widgets/app_update_dialog.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/device_card.dart';
import '../widgets/device_form_modal.dart';
import '../widgets/discover_modal.dart';
import '../widgets/mobile_wake_view.dart';
import '../widgets/settings_modal.dart';
import '../widgets/toast_overlay.dart';
import '../widgets/wol_button.dart';
import '../widgets/wol_help_modal.dart';

/// Unified responsive Wake-on-LAN dashboard across mobile and desktop screens.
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
  bool _isCheckingForUpdates = false;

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
        if (Platform.isAndroid) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _checkForAppUpdates(silent: true);
          });
        }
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
      final result = await widget.wolService.wakeDevice(
        device,
        settings: _settings,
      );
      final updatedDevice = await widget.deviceRepository.recordWake(
        device.id,
        at: result.transmittedAt,
      );
      if (mounted) {
        if (updatedDevice != null) {
          setState(() {
            _devices = [
              for (final item in _devices)
                if (item.id == updatedDevice.id) updatedDevice else item,
            ];
          });
        }
        widget.toastController.success(
          'Sent wake packet to ${device.name} '
          '(${result.resolvedAddress}:${result.port}). '
          'Target power state is not reported by WoL.',
        );
      }
      return true;
    } catch (e) {
      if (mounted) {
        final raw = e.toString();
        final message = raw.isNotEmpty ? raw : 'Failed to wake ${device.name}';
        final needsRouter =
            _settings.syncArpWithWake && !_settings.hasRouterConfig;
        widget.toastController.error(
          needsRouter
              ? '$message Open Settings to configure OpenWrt router credentials.'
              : message,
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
          'ARP cache refreshed (${found.length} host${found.length == 1 ? '' : 's'} reachable)',
        );
      }
    } catch (_) {
      if (mounted) {
        widget.toastController.error(
          'Failed to refresh ARP cache.',
          duration: const Duration(seconds: 6),
        );
      }
    }
  }

  Future<void> _openAddModal({
    String? prefillMac,
    String? prefillHost,
    String? prefillDiscoveredIp,
  }) async {
    await showDeviceFormModal(
      context: context,
      prefillMacAddress: prefillMac,
      prefillHost: prefillHost,
      prefillDiscoveredIp: prefillDiscoveredIp,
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
      message:
          'Remove "${device.name}" from your saved devices? This cannot be undone.',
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
    } catch (_) {
      if (mounted) {
        widget.toastController.error('Failed to delete device');
      }
    }
  }

  Future<void> _openDiscoverModal() async {
    await showDiscoverModal(
      context: context,
      existingDevices: _devices,
      onScan: () => widget.discoveryService.discoverDevices(activeProbe: true),
      onGetSubnets: () => widget.discoveryService.getLocalSubnets(),
      onSelect: (discovered) {
        _openAddModal(
          prefillMac: discovered.macAddress ?? '',
          prefillDiscoveredIp: discovered.ipAddress,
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
          widget.toastController.success('Settings saved');
        }
      },
    );
  }

  Future<void> _toggleNetworkMode() async {
    final updated = _settings.copyWith(
      internalNetwork: !_settings.internalNetwork,
    );
    setState(() => _settings = updated);
    try {
      await widget.settingsRepository.saveSettings(updated);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _settings = _settings.copyWith(
          internalNetwork: !updated.internalNetwork,
        ),
      );
      widget.toastController.error('Failed to save network mode');
    }
  }

  Future<void> _openHelpModal() async {
    await showWolHelpModal(context: context);
  }

  Future<void> _checkForAppUpdates({bool silent = false}) async {
    if (_isCheckingForUpdates) return;
    _isCheckingForUpdates = true;
    try {
      final updateService = AppUpdateService();
      final release = await updateService.checkForUpdate();
      if (!mounted) return;
      if (release == null) {
        if (!silent) widget.toastController.success('WOL is up to date');
        return;
      }
      await showAppUpdateDialog(
        context: context,
        updateService: updateService,
        release: release,
      );
    } catch (error) {
      if (mounted && !silent) {
        widget.toastController.error('Could not check for updates: $error');
      }
    } finally {
      _isCheckingForUpdates = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.graphite950,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final isSm = width >= 480;
          final isMd = width >= 680;
          final isLg = width >= 1024;
          final isXl = width >= 1280;

          final headerHorizontalPadding = isLg ? 48.0 : (isMd ? 32.0 : 16.0);
          final mainHorizontalPadding = isMd ? 32.0 : 16.0;

          return Column(
            children: [
              // Sticky Top Bar with SafeArea support for Android notches/status bar
              ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: AppColors.graphite950.withValues(alpha: 0.88),
                      border: const Border(
                        bottom: BorderSide(color: AppColors.graphite800),
                      ),
                    ),
                    child: SafeArea(
                      bottom: false,
                      child: SizedBox(
                        height: 56,
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: headerHorizontalPadding,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: AppColors.busbar500,
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                child: const Icon(
                                  Icons.power_settings_new,
                                  size: 17,
                                  color: AppColors.graphite950,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Row(
                                  children: [
                                    Text(
                                      'WOL',
                                      style: AppTypography.sans(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.8,
                                        color: AppColors.frost,
                                      ),
                                    ),
                                    if (isSm) ...[
                                      const SizedBox(width: 10),
                                      Flexible(
                                        child: Text(
                                          'Wake-on-LAN',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.sans(
                                            fontSize: 13,
                                            color: AppColors.ash500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Tooltip(
                                message: _settings.internalNetwork
                                    ? 'Internal LAN router profile'
                                    : 'External internet router profile',
                                child: Semantics(
                                  button: true,
                                  label: 'Network mode',
                                  value: _settings.internalNetwork
                                      ? 'LAN'
                                      : 'External',
                                  child: SizedBox(
                                    height: 32,
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(8),
                                        onTap: _toggleNetworkMode,
                                        child: Container(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: width < 360 ? 4 : 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.busbar500
                                                .withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            border: Border.all(
                                              color: AppColors.busbar500
                                                  .withValues(alpha: 0.45),
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            _settings.internalNetwork
                                                ? (width < 480
                                                      ? 'LAN'
                                                      : 'INTERNAL · LAN')
                                                : (width < 480
                                                      ? (width < 360
                                                            ? 'EXT'
                                                            : 'EXTERNAL')
                                                      : 'EXTERNAL · INTERNET'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.sans(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.busbar400,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              SizedBox(
                                width: width < 360 ? 32 : 44,
                                height: 44,
                                child: IconButton(
                                  padding: EdgeInsets.zero,
                                  tooltip: 'Setup Guide',
                                  onPressed: _openHelpModal,
                                  icon: const Icon(
                                    Icons.help_outline,
                                    size: 20,
                                    color: AppColors.ash400,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: width < 360 ? 32 : 44,
                                height: 44,
                                child: Platform.isAndroid
                                    ? PopupMenuButton<String>(
                                        tooltip: 'Settings and updates',
                                        onSelected: (value) {
                                          if (value == 'settings') {
                                            _openSettingsModal();
                                          } else if (value == 'updates') {
                                            _checkForAppUpdates();
                                          }
                                        },
                                        itemBuilder: (context) => [
                                          if (Platform.isAndroid)
                                            const PopupMenuItem(
                                              value: 'updates',
                                              child: Row(
                                                children: [
                                                  Icon(
                                                    Icons.system_update_alt,
                                                    size: 18,
                                                  ),
                                                  SizedBox(width: 10),
                                                  Text('Check for updates'),
                                                ],
                                              ),
                                            ),
                                          const PopupMenuItem(
                                            value: 'settings',
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.settings_outlined,
                                                  size: 18,
                                                ),
                                                SizedBox(width: 10),
                                                Text('Settings'),
                                              ],
                                            ),
                                          ),
                                        ],
                                        child: const Icon(
                                          Icons.settings_outlined,
                                          size: 20,
                                          color: AppColors.ash400,
                                        ),
                                      )
                                    : IconButton(
                                        tooltip: 'Settings',
                                        padding: EdgeInsets.zero,
                                        onPressed: _openSettingsModal,
                                        icon: const Icon(
                                          Icons.settings_outlined,
                                          size: 20,
                                          color: AppColors.ash400,
                                        ),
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

              Expanded(
                child: LayoutBuilder(
                  builder: (context, bodyConstraints) {
                    final needsScroll = bodyConstraints.maxHeight < 480;
                    final content = SizedBox(
                      height: needsScroll ? 540 : null,
                      child: Column(
                        children: [
                          Expanded(
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1536,
                                ),
                                child: Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    mainHorizontalPadding,
                                    12,
                                    mainHorizontalPadding,
                                    8,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _buildSectionHeader(),
                                      SizedBox(height: isMd ? 16 : 10),
                                      Expanded(
                                        child: _buildBody(
                                          isMd: isMd,
                                          isLg: isLg,
                                          isXl: isXl,
                                          shortWindow:
                                              constraints.maxHeight < 480,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (!_settings.syncArpWithWake)
                            SafeArea(
                              top: false,
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 1536,
                                  ),
                                  child: Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      mainHorizontalPadding,
                                      8,
                                      mainHorizontalPadding,
                                      12,
                                    ),
                                    child: ArpRefreshBar(
                                      onRefresh: _handleRefreshArpFooter,
                                      lastRefreshedAt: _settings.lastArpRefresh,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                    return needsScroll
                        ? SingleChildScrollView(child: content)
                        : content;
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader() {
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('DEVICES', style: AppTypography.eyebrow),
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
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
            Text(
              _devices.length == 1 ? 'saved' : 'saved',
              style: AppTypography.sans(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppColors.ash500,
              ),
            ),
          ],
        ),
      ],
    );

    final actions = Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        WolButton(
          variant: WolButtonVariant.secondary,
          size: WolButtonSize.normal,
          tooltip: 'Scan local network for devices',
          onPressed: _openDiscoverModal,
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.radar, size: 16),
              SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Scan LAN',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        WolButton(
          variant: WolButtonVariant.primary,
          size: WolButtonSize.normal,
          tooltip: 'Add a new computer',
          onPressed: () => _openAddModal(),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add, size: 16),
              SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Add Device',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 480) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [titleBlock, const SizedBox(height: 14), actions],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(child: titleBlock),
            const SizedBox(width: 16),
            actions,
          ],
        );
      },
    );
  }

  Widget _buildBody({
    required bool isMd,
    required bool isLg,
    required bool isXl,
    required bool shortWindow,
  }) {
    if (_isLoading) {
      final cols = isXl ? 4 : (isLg ? 3 : (isMd ? 2 : 1));
      return SingleChildScrollView(
        child: AnimatedBuilder(
          animation: _skeletonPulseController,
          builder: (context, _) {
            final opacity = 0.45 + 0.35 * _skeletonPulseController.value;
            return _ResponsiveCardGrid(
              columns: cols,
              children: [
                for (var i = 0; i < (cols == 1 ? 2 : cols); i++)
                  Opacity(
                    opacity: opacity,
                    child: Container(
                      height: 172,
                      decoration: BoxDecoration(
                        color: AppColors.graphite850.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.graphite800),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      );
    }

    if (_devices.isEmpty) {
      return SingleChildScrollView(
        child: CustomPaint(
          painter: _DashedBorderPainter(
            color: AppColors.graphite700,
            radius: 12,
          ),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: isMd ? 48 : 20,
              vertical: isMd ? 44 : 32,
            ),
            decoration: BoxDecoration(
              color: AppColors.graphite900.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.graphite850,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.graphite800),
                  ),
                  child: const Icon(
                    Icons.power_settings_new,
                    size: 28,
                    color: AppColors.busbar400,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'No saved devices yet',
                  textAlign: TextAlign.center,
                  style: AppTypography.sans(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppColors.frost,
                  ),
                ),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Text(
                    'Add a computer\'s MAC address to wake it remotely over Wi-Fi, LAN, or your router.',
                    textAlign: TextAlign.center,
                    style: AppTypography.sans(
                      fontSize: 14,
                      color: AppColors.ash400,
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: [
                    WolButton(
                      variant: WolButtonVariant.primary,
                      onPressed: () => _openAddModal(),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add, size: 16),
                          SizedBox(width: 8),
                          Text('Add First Device'),
                        ],
                      ),
                    ),
                    WolButton(
                      variant: WolButtonVariant.secondary,
                      onPressed: _openDiscoverModal,
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.radar, size: 16),
                          SizedBox(width: 8),
                          Text('Scan Local Network'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                WolButton(
                  variant: WolButtonVariant.ghost,
                  size: WolButtonSize.sm,
                  onPressed: _openHelpModal,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.help_outline, size: 14),
                      SizedBox(width: 6),
                      Text('How Wake-on-LAN works'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final visibleDevices = _devices;

    if (!isMd) {
      final wakeView = MobileWakeView(
        devices: visibleDevices,
        onWake: _handleWakeDevice,
        onEdit: _openEditModal,
        onDelete: _confirmDeleteDevice,
      );
      if (shortWindow) {
        return SingleChildScrollView(
          child: SizedBox(height: 340, child: wakeView),
        );
      }
      return wakeView;
    }

    final cols = isXl ? 4 : (isLg ? 3 : (isMd ? 2 : 1));
    final cards = [
      for (var i = 0; i < visibleDevices.length; i++)
        _StaggeredGridItem(
          key: ValueKey(visibleDevices[i].id),
          index: i,
          child: DeviceCard(
            device: visibleDevices[i],
            onWake: _handleWakeDevice,
            onEdit: () => _openEditModal(visibleDevices[i]),
            onDelete: () => _confirmDeleteDevice(visibleDevices[i]),
            onCopyMac: () =>
                widget.toastController.success('MAC copied to clipboard'),
          ),
        ),
    ];

    return SingleChildScrollView(
      child: _ResponsiveCardGrid(columns: cols, children: cards),
    );
  }
}

/// Arranges cards cleanly in natural-height rows so text never clips or
/// overflows across font scales or breakpoints.
class _ResponsiveCardGrid extends StatelessWidget {
  const _ResponsiveCardGrid({required this.columns, required this.children});

  final int columns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (columns <= 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            children[i],
          ],
        ],
      );
    }

    final rows = <Widget>[];
    for (var start = 0; start < children.length; start += columns) {
      final rowChildren = <Widget>[];
      for (var col = 0; col < columns; col++) {
        if (col > 0) rowChildren.add(const SizedBox(width: 16));
        final idx = start + col;
        rowChildren.add(
          Expanded(
            child: idx < children.length
                ? children[idx]
                : const SizedBox.shrink(),
          ),
        );
      }
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 16));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: rowChildren,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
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
    final delayMs = (index * 45).clamp(0, 270);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 180 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, value, childWidget) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset((1 - value) * -8, 0),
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
