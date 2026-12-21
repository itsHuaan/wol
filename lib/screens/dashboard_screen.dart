import 'dart:io' show Platform;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/app_settings.dart';
import '../models/device.dart';
import '../repositories/device_repository.dart';
import '../repositories/settings_repository.dart';
import '../services/app_update_service.dart';
import '../services/network_discovery_service.dart';
import '../services/wol_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_update_dialog.dart';
import '../widgets/arp_refresh_bar.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/device_card.dart';
import '../widgets/mobile_wake_view.dart';
import '../widgets/one_ui_components.dart';
import '../widgets/toast_overlay.dart';
import '../widgets/wol_button.dart';
import 'device_form_page.dart';
import 'settings_page.dart';

import 'package:flutter_svg/flutter_svg.dart';

/// Unified responsive Samsung One UI Wake-on-LAN dashboard across mobile,
/// tablet, and desktop layouts.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.deviceRepository,
    required this.settingsRepository,
    required this.wolService,
    required this.discoveryService,
    required this.toastController,
    this.onThemeModeChanged,
  });

  final DeviceRepository deviceRepository;
  final SettingsRepository settingsRepository;
  final WolService wolService;
  final NetworkDiscoveryService discoveryService;
  final ToastController toastController;
  final ValueChanged<AppThemeMode>? onThemeModeChanged;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with TickerProviderStateMixin {
  List<Device> _devices = [];
  String? _selectedDeviceId;
  OneUiNavDestination _activeDestination = OneUiNavDestination.devices;
  int _settingsPageRevision = 0;
  AppSettings _settings = const AppSettings();
  bool _isLoading = true;
  bool _isCheckingForUpdates = false;
  static const MethodChannel _widgetWakeChannel = MethodChannel(
    'com.itshuaan.wol/widget_wake',
  );
  String? _pendingWidgetWakeDeviceId;

  late final AnimationController _skeletonPulseController;

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) {
      _widgetWakeChannel.setMethodCallHandler(_handleWidgetWakeMethodCall);
    }
    _skeletonPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _loadInitialData();
  }

  @override
  void dispose() {
    if (Platform.isAndroid) {
      _widgetWakeChannel.setMethodCallHandler(null);
    }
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
        widget.deviceRepository.loadSelectedDeviceId(),
      ]);
      if (!mounted) return;
      final devices = results[0] as List<Device>;
      final loadedSettings = results[1] as AppSettings;
      final savedSelectedDeviceId = results[2] as String?;
      final selectedDeviceId =
          devices.any((device) => device.id == savedSelectedDeviceId)
          ? savedSelectedDeviceId
          : null;
      setState(() {
        _devices = devices;
        _selectedDeviceId = selectedDeviceId;
        _settings = loadedSettings;
        if (_activeDestination == OneUiNavDestination.devices) {
          _settingsPageRevision++;
        }
      });
      widget.onThemeModeChanged?.call(loadedSettings.themeMode);
      if (savedSelectedDeviceId != null && selectedDeviceId == null) {
        await _saveSelectedDeviceId(null);
      }
    } catch (_) {
      if (mounted) {
        widget.toastController.error('Failed to load devices');
      }
    } finally {
      if (mounted) {
        _skeletonPulseController.stop();
        setState(() => _isLoading = false);
        await _consumeWidgetWakeRequest();
        final pendingId = _pendingWidgetWakeDeviceId;
        _pendingWidgetWakeDeviceId = null;
        if (pendingId != null) {
          await _wakeDeviceFromWidget(pendingId);
        }
      }
    }
  }

  Future<dynamic> _handleWidgetWakeMethodCall(MethodCall call) async {
    if (call.method == 'wakeRequestAvailable') {
      await _consumeWidgetWakeRequest();
    }
    return null;
  }

  Future<void> _consumeWidgetWakeRequest() async {
    if (!Platform.isAndroid) return;
    try {
      final deviceId = await _widgetWakeChannel.invokeMethod<String?>(
        'consumeWakeRequest',
      );
      if (deviceId == null || deviceId.isEmpty || !mounted) return;
      if (_isLoading) {
        _pendingWidgetWakeDeviceId = deviceId;
      } else {
        await _wakeDeviceFromWidget(deviceId);
      }
    } on MissingPluginException {
      // Android launcher widgets are unavailable in widget-test environments.
    } on PlatformException {
      // A launcher request should not interrupt dashboard loading.
    }
  }

  Future<void> _wakeDeviceFromWidget(String deviceId) async {
    Device? target;
    for (final device in _devices) {
      if (device.id == deviceId) {
        target = device;
        break;
      }
    }
    if (target == null) {
      widget.toastController.error('This widget’s device is no longer saved');
      return;
    }
    await _handleWakeDevice(target);
  }

  Future<void> _refreshDevices() async {
    try {
      final loaded = await widget.deviceRepository.loadDevices();
      if (!mounted) return;
      final selectedDeviceId =
          loaded.any((device) => device.id == _selectedDeviceId)
          ? _selectedDeviceId
          : null;
      setState(() {
        _devices = loaded;
        _selectedDeviceId = selectedDeviceId;
      });
      if (selectedDeviceId == null) {
        await _saveSelectedDeviceId(null);
      }
    } catch (_) {
      if (mounted) widget.toastController.error('Failed to load devices');
    }
  }

  Future<void> _handleSelectedDeviceChanged(String deviceId) async {
    if (mounted) {
      setState(() => _selectedDeviceId = deviceId);
    } else {
      _selectedDeviceId = deviceId;
    }
    await _saveSelectedDeviceId(deviceId);
  }

  Future<void> _saveSelectedDeviceId(String? deviceId) async {
    try {
      await widget.deviceRepository.saveSelectedDeviceId(deviceId);
    } catch (_) {
      if (mounted) {
        widget.toastController.error('Failed to save selected device');
      }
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
          '(${result.resolvedAddress}:${result.port})',
        );
      }
      return true;
    } catch (e) {
      if (mounted) {
        final raw = e.toString();
        final message = raw.isNotEmpty ? raw : 'Failed to wake ${device.name}';
        final needsRouter =
            _settings.syncArpWithWake &&
            !_settings.hasRouterConfigFor(device.internalNetwork);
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

  Future<void> _setSyncArpWithWake(bool enabled) async {
    final previous = _settings;
    final updated = previous.copyWith(syncArpWithWake: enabled);
    setState(() => _settings = updated);
    try {
      await widget.settingsRepository.saveSettings(updated);
    } catch (_) {
      if (!mounted) return;
      setState(() => _settings = previous);
      widget.toastController.error('Failed to save wake behavior');
    }
  }

  Future<void> _openAddPage({
    String? prefillMac,
    String? prefillHost,
    String? prefillDiscoveredIp,
  }) async {
    await openDeviceFormPage(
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
          internalNetwork: data.internalNetwork,
        );
        widget.toastController.success('Device added');
        await _refreshDevices();
      },
    );
  }

  Future<void> _openEditPage(Device device) async {
    await openDeviceFormPage(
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
            internalNetwork: data.internalNetwork,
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
        final deletedSelectedDevice = _selectedDeviceId == device.id;
        setState(() {
          _devices = _devices.where((d) => d.id != device.id).toList();
          if (deletedSelectedDevice) {
            _selectedDeviceId = _devices.isEmpty ? null : _devices.first.id;
          }
        });
        if (deletedSelectedDevice) {
          await _saveSelectedDeviceId(_selectedDeviceId);
        }
        widget.toastController.success('Device deleted');
      }
    } catch (_) {
      if (mounted) {
        widget.toastController.error('Failed to delete device');
      }
    }
  }

  void _closeSettingsPage() {
    setState(() {
      _activeDestination = OneUiNavDestination.devices;
      _settingsPageRevision++;
    });
  }

  Future<void> _checkForAppUpdates() async {
    if (_isCheckingForUpdates) return;
    _isCheckingForUpdates = true;
    try {
      final updateService = AppUpdateService();
      final release = await updateService.checkForUpdate();
      if (!mounted) return;
      if (release == null) {
        widget.toastController.success('WoL is up to date');
        return;
      }
      await showAppUpdateDialog(
        context: context,
        updateService: updateService,
        release: release,
      );
    } catch (error) {
      if (mounted) {
        widget.toastController.error('Could not check for updates: $error');
      }
    } finally {
      _isCheckingForUpdates = false;
    }
  }

  void _handleDestinationSelected(OneUiNavDestination destination) {
    if (_activeDestination == destination) return;
    setState(() => _activeDestination = destination);
  }

  void _openSettingsPage() {
    _handleDestinationSelected(OneUiNavDestination.settings);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;

    return PopScope<Object?>(
      canPop: _activeDestination == OneUiNavDestination.devices,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _activeDestination == OneUiNavDestination.settings) {
          _closeSettingsPage();
        }
      },
      child: Scaffold(
        backgroundColor: colors.canvas,
        body: LayoutBuilder(
          builder: (context, outerConstraints) {
            final outerWidth = outerConstraints.maxWidth;
            final hasRailOrSidebar = outerWidth >= OneUiBreakpoints.tablet;
            final hasSidebar = outerWidth >= OneUiBreakpoints.desktop;

            return OneUiNavShell(
              currentDestination: _activeDestination,
              onDestinationSelected: _handleDestinationSelected,
              child: IndexedStack(
                index: _activeDestination.index,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      final height = constraints.maxHeight;
                      final isSm = width >= OneUiBreakpoints.compact;
                      final isTablet =
                          hasRailOrSidebar || width >= OneUiBreakpoints.tablet;
                      final isDesktop =
                          hasSidebar || width >= OneUiBreakpoints.desktop;
                      final isWide = width >= OneUiBreakpoints.wide;
                      final isUltraShort =
                          height < OneUiBreakpoints.ultraShortWindow;
                      final needsScroll = height < OneUiBreakpoints.shortWindow;

                      final horizontalPadding = hasSidebar
                          ? 36.0
                          : (hasRailOrSidebar ? 28.0 : 16.0);
                      final showTopBrand = !hasSidebar;
                      final showTopSettingsFallback =
                          !hasRailOrSidebar && isUltraShort;

                      return Column(
                        children: [
                          if (showTopBrand || showTopSettingsFallback)
                            _buildCompactTopBar(
                              context: context,
                              availableWidth: width,
                              horizontalPadding: horizontalPadding,
                              showSubtitle: isSm && !hasRailOrSidebar,
                              showSettingsButton: showTopSettingsFallback,
                              showBrand: showTopBrand,
                            ),
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, bodyConstraints) {
                                final content = SizedBox(
                                  height: needsScroll ? 580 : null,
                                  child: Column(
                                    children: [
                                      Expanded(
                                        child: Center(
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              maxWidth:
                                                  OneUiSpacing.pageMaxWidth,
                                            ),
                                            child: SafeArea(
                                              top:
                                                  !(showTopBrand ||
                                                      showTopSettingsFallback),
                                              bottom: false,
                                              left: false,
                                              right: false,
                                              child: Padding(
                                                padding: EdgeInsets.fromLTRB(
                                                  horizontalPadding,
                                                  hasRailOrSidebar ? 22 : 6,
                                                  horizontalPadding,
                                                  6,
                                                ),
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment
                                                          .stretch,
                                                  children: [
                                                    _buildDashboardHeader(
                                                      context: context,
                                                      isCompact: needsScroll,
                                                      showWakeModeInHeader:
                                                          hasSidebar,
                                                    ),
                                                    SizedBox(
                                                      height: hasRailOrSidebar
                                                          ? 20
                                                          : 12,
                                                    ),
                                                    Expanded(
                                                      child: _buildBody(
                                                        isTablet: isTablet,
                                                        isDesktop: isDesktop,
                                                        isWide: isWide,
                                                        shortWindow:
                                                            needsScroll,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Visibility(
                                        visible: !_settings.syncArpWithWake,
                                        maintainState: true,
                                        maintainAnimation: true,
                                        maintainSize: true,
                                        child: SafeArea(
                                          top: false,
                                          bottom:
                                              hasRailOrSidebar || isUltraShort,
                                          child: Center(
                                            child: ConstrainedBox(
                                              constraints: const BoxConstraints(
                                                maxWidth:
                                                    OneUiSpacing.pageMaxWidth,
                                              ),
                                              child: Padding(
                                                padding: EdgeInsets.fromLTRB(
                                                  horizontalPadding,
                                                  6,
                                                  horizontalPadding,
                                                  hasRailOrSidebar ? 14 : 8,
                                                ),
                                                child: ArpRefreshBar(
                                                  onRefresh:
                                                      _handleRefreshArpFooter,
                                                  lastRefreshedAt:
                                                      _settings.lastArpRefresh,
                                                ),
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
                  SettingsPage(
                    key: ValueKey(_settingsPageRevision),
                    initialSettings: _settings,
                    showUpdateChecker: Platform.isAndroid,
                    showDeviceTransfer: Platform.isAndroid,
                    deviceRepository: widget.deviceRepository,
                    onDevicesChanged: _refreshDevices,
                    onCheckForUpdates: _checkForAppUpdates,
                    onThemeModeChanged: widget.onThemeModeChanged,
                    onAutoSave: (updated) async {
                      await widget.settingsRepository.saveSettings(updated);
                      if (mounted) {
                        setState(() => _settings = updated);
                        widget.onThemeModeChanged?.call(updated.themeMode);
                      }
                    },
                    onSave: (updated) async {
                      await widget.settingsRepository.saveSettings(updated);
                      if (mounted) {
                        setState(() => _settings = updated);
                        widget.onThemeModeChanged?.call(updated.themeMode);
                        widget.toastController.success('Settings saved');
                      }
                    },
                    embedded: true,
                    showBackButton: !hasRailOrSidebar,
                    onClose: _closeSettingsPage,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildCompactTopBar({
    required BuildContext context,
    required double availableWidth,
    required double horizontalPadding,
    required bool showSubtitle,
    required bool showSettingsButton,
    required bool showBrand,
  }) {
    final colors = context.oneUi;
    final isVeryNarrow = availableWidth < 320;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          6,
          horizontalPadding,
          2,
        ),
        child: SizedBox(
          height: 40,
          child: Row(
            children: [
              if (showBrand) ...[
                if (!isVeryNarrow) ...[
                  Container(
                    width: 32,
                    height: 32,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: colors.primary,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: SvgPicture.asset(
                      'assets/icons/bell_wi_fi.svg',
                      width: 18,
                      height: 18,
                      colorFilter: ColorFilter.mode(
                        colors.onPrimary,
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Row(
                    children: [
                      Text(
                        'WoL',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          color: colors.textPrimary,
                        ),
                      ),
                      if (showSubtitle) ...[
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Wake-on-LAN',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.textTertiary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ] else
                const Spacer(),
              _buildWakeModeToggle(context),
              if (showSettingsButton) ...[
                const SizedBox(width: 4),
                SizedBox(
                  width: isVeryNarrow ? 36 : 44,
                  height: 44,
                  child: IconButton(
                    tooltip: 'Settings',
                    padding: EdgeInsets.zero,
                    onPressed: _openSettingsPage,
                    icon: Icon(
                      Icons.settings_outlined,
                      size: 20,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWakeModeToggle(BuildContext context) {
    final colors = context.oneUi;
    final fullMode = _settings.syncArpWithWake;
    final activeColor = fullMode ? colors.primary : colors.textSecondary;

    return Semantics(
      container: true,
      button: true,
      excludeSemantics: true,
      label: 'Wake mode',
      value: fullMode ? 'Router sync plus magic packet' : 'Magic packet only',
      child: Tooltip(
        excludeFromSemantics: true,
        message: fullMode
            ? 'Full wake: router sync + magic packet'
            : 'Magic packet only · tap for full wake',
        child: Material(
          color: fullMode ? colors.primarySoft : colors.surface,
          borderRadius: BorderRadius.circular(OneUiRadius.pill),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _setSyncArpWithWake(!fullMode),
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(OneUiRadius.pill),
                border: Border.all(
                  color: fullMode
                      ? colors.primary.withValues(alpha: 0.45)
                      : (colors.isDark ? colors.border : colors.divider),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    fullMode ? Icons.sync_rounded : Icons.bolt_rounded,
                    size: 16,
                    color: activeColor,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    fullMode ? 'FULL' : 'PACKET',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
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

  Widget _buildDashboardHeader({
    required BuildContext context,
    required bool isCompact,
    required bool showWakeModeInHeader,
  }) {
    final colors = context.oneUi;
    final countText = _isLoading ? '—' : '${_devices.length}';

    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Devices',
          style: AppTypography.pageTitle(context, compact: isCompact),
        ),
        const SizedBox(height: 4),
        Text(
          '$countText saved',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: colors.textSecondary,
          ),
        ),
      ],
    );

    final actions = Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (showWakeModeInHeader) _buildWakeModeToggle(context),
        WolButton(
          variant: WolButtonVariant.primary,
          size: WolButtonSize.normal,
          tooltip: 'Add a new computer',
          onPressed: () => _openAddPage(),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_rounded, size: 18),
              SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Add',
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
        if (constraints.maxWidth < 340) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              titleBlock,
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  WolButton(
                    variant: WolButtonVariant.primary,
                    size: WolButtonSize.normal,
                    tooltip: 'Add a new computer',
                    onPressed: () => _openAddPage(),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_rounded, size: 18),
                        SizedBox(width: 5),
                        Text('Add'),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          );
        }
        if (constraints.maxWidth < OneUiBreakpoints.compact) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Devices',
                      style: AppTypography.pageTitle(
                        context,
                        compact: isCompact,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$countText saved',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              WolButton(
                variant: WolButtonVariant.primary,
                size: WolButtonSize.normal,
                tooltip: 'Add a new computer',
                onPressed: () => _openAddPage(),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, size: 18),
                    SizedBox(width: 5),
                    Text('Add'),
                  ],
                ),
              ),
            ],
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
    required bool isTablet,
    required bool isDesktop,
    required bool isWide,
    required bool shortWindow,
  }) {
    final colors = context.oneUi;

    if (_isLoading) {
      final cols = isWide ? 4 : (isDesktop ? 3 : (isTablet ? 2 : 1));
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
                      height: 192,
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(OneUiRadius.card),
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
        child: OneUiCard(
          radius: OneUiRadius.panel,
          padding: EdgeInsets.symmetric(
            horizontal: isTablet ? 48 : 18,
            vertical: isTablet ? 48 : 18,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Container(
              //   width: 68,
              //   height: 68,
              //   decoration: BoxDecoration(
              //     color: colors.primarySoft,
              //     shape: BoxShape.circle,
              //   ),
              //   child: Icon(
              //     Icons.power_settings_new_rounded,
              //     size: 32,
              //     color: colors.primary,
              //   ),
              // ),
              const SizedBox(height: 18),
              Text(
                'No saved devices yet',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Text(
                  'Add devices to wake them remotely over the Internet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: colors.textSecondary,
                    height: 1.45,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              // Wrap(
              //   spacing: 12,
              //   runSpacing: 12,
              //   alignment: WrapAlignment.center,
              //   children: [
              //     WolButton(
              //       variant: WolButtonVariant.primary,
              //       onPressed: () => _openAddPage(),
              //       child: const Row(
              //         mainAxisSize: MainAxisSize.min,
              //         children: [
              //           Icon(Icons.add_rounded, size: 18),
              //           SizedBox(width: 8),
              //           Flexible(
              //             child: Text(
              //               'Add First Device',
              //               maxLines: 1,
              //               overflow: TextOverflow.ellipsis,
              //             ),
              //           ),
              //         ],
              //       ),
              //     ),
              //   ],
              // ),
            ],
          ),
        ),
      );
    }

    final visibleDevices = _devices;

    if (!isTablet) {
      final wakeView = MobileWakeView(
        devices: visibleDevices,
        initialSelectedDeviceId: _selectedDeviceId,
        onWake: _handleWakeDevice,
        onSelectedDeviceChanged: _handleSelectedDeviceChanged,
        onEdit: _openEditPage,
        onDelete: _confirmDeleteDevice,
        onCopyMac: () =>
            widget.toastController.success('MAC copied to clipboard'),
      );
      if (shortWindow) {
        return SingleChildScrollView(
          child: SizedBox(height: 330, child: wakeView),
        );
      }
      return wakeView;
    }

    final cols = isWide ? 4 : (isDesktop ? 3 : 2);
    final cards = [
      for (var i = 0; i < visibleDevices.length; i++)
        _StaggeredGridItem(
          key: ValueKey(visibleDevices[i].id),
          index: i,
          child: DeviceCard(
            device: visibleDevices[i],
            onWake: _handleWakeDevice,
            onEdit: () => _openEditPage(visibleDevices[i]),
            onDelete: () => _confirmDeleteDevice(visibleDevices[i]),
            onCopyMac: () =>
                widget.toastController.success('MAC copied to clipboard'),
          ),
        ),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 12),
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
            if (i > 0) const SizedBox(height: 14),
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
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final delayMs = (index * 40).clamp(0, 220);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 180 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, value, childWidget) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 8),
            child: childWidget,
          ),
        );
      },
      child: child,
    );
  }
}
