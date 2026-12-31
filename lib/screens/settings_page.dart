import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/app_settings.dart';
import '../repositories/device_repository.dart';
import '../services/app_update_service.dart';
import '../services/device_transfer_service.dart';
import '../theme/app_theme.dart';
import '../utils/network_validators.dart';
import '../widgets/ui_components.dart';
import '../widgets/wol_button.dart';
import '../widgets/wol_input.dart';

enum _DeviceTransferAction { export, import }

/// Navigates to the dedicated Settings page.
Future<void> openSettingsPage({
  required BuildContext context,
  required AppSettings initialSettings,
  required Future<void> Function(AppSettings updated) onSave,
  Future<void> Function(AppSettings updated)? onAutoSave,
  required Future<void> Function() onCheckForUpdates,
  required bool showUpdateChecker,
  DeviceRepository? deviceRepository,
  bool showDeviceTransfer = false,
  Future<void> Function()? onDevicesChanged,
  ValueChanged<AppThemeMode>? onThemeModeChanged,
  ValueChanged<UiNavDestination>? onNavigate,
}) async {
  await Navigator.of(context).push<void>(
    UiPageRoute<void>(
      builder: (_) => SettingsPage(
        initialSettings: initialSettings,
        onSave: onSave,
        onAutoSave: onAutoSave,
        onCheckForUpdates: onCheckForUpdates,
        showUpdateChecker: showUpdateChecker,
        deviceRepository: deviceRepository,
        showDeviceTransfer: showDeviceTransfer,
        onDevicesChanged: onDevicesChanged,
        onThemeModeChanged: onThemeModeChanged,
        onNavigate: onNavigate,
      ),
    ),
  );
}

/// Dedicated responsive page for theme, router profiles,
/// security, device backup, and app updates.
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.initialSettings,
    required this.onSave,
    this.onAutoSave,
    required this.onCheckForUpdates,
    required this.showUpdateChecker,
    this.deviceRepository,
    this.showDeviceTransfer = false,
    this.onDevicesChanged,
    this.onThemeModeChanged,
    this.onNavigate,
    this.embedded = false,
    this.showBackButton,
    this.onClose,
    this.settingsReady = true,
    this.settingsLoadError,
  });

  final AppSettings initialSettings;
  final Future<void> Function(AppSettings updated) onSave;
  final Future<void> Function(AppSettings updated)? onAutoSave;
  final Future<void> Function() onCheckForUpdates;
  final bool showUpdateChecker;
  final DeviceRepository? deviceRepository;
  final bool showDeviceTransfer;
  final Future<void> Function()? onDevicesChanged;
  final ValueChanged<AppThemeMode>? onThemeModeChanged;
  final ValueChanged<UiNavDestination>? onNavigate;
  final bool embedded;
  final bool? showBackButton;
  final VoidCallback? onClose;
  final bool settingsReady;
  final String? settingsLoadError;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late AppSettings _savedSettings;
  late AppThemeMode _themeMode;
  late bool _editingLanRouter;
  late bool _routerInsecureTls;
  bool _hasRouterChanges = false;
  bool _isSaving = false;
  bool _isCheckingForUpdates = false;
  _DeviceTransferAction? _activeDeviceTransfer;
  String? _deviceTransferNotice;
  bool _deviceTransferNoticeIsError = false;
  int _autoSaveSeq = 0;
  late final TextEditingController _lanRouterHostController;
  late final TextEditingController _lanRouterUserController;
  late final TextEditingController _lanRouterPassController;
  late final TextEditingController _wanRouterHostController;
  late final TextEditingController _wanRouterUserController;
  late final TextEditingController _wanRouterPassController;
  late final TextEditingController _timeoutController;

  String? _timeoutError;
  String? _lanRouterHostError;
  String? _wanRouterHostError;
  String? _saveError;
  String? _routerSaveError;
  late final Future<String?> _appVersion;

  List<TextEditingController> get _routerControllers => [
    _lanRouterHostController,
    _lanRouterUserController,
    _lanRouterPassController,
    _wanRouterHostController,
    _wanRouterUserController,
    _wanRouterPassController,
    _timeoutController,
  ];

  void _syncControllerIfUnchanged(
    TextEditingController controller,
    String previousValue,
    String latestValue, {
    String Function(String value)? normalize,
  }) {
    final normalizeValue = normalize ?? (value) => value;
    if (normalizeValue(controller.text) == normalizeValue(previousValue)) {
      controller.text = latestValue;
    }
  }

  @override
  void initState() {
    super.initState();
    _appVersion = AppUpdateService()
        .getInstalledVersion()
        .then<String?>((version) => version)
        .catchError((_) => null);
    final s = widget.initialSettings;
    _savedSettings = s;
    _themeMode = s.themeMode;
    _editingLanRouter = false;
    _routerInsecureTls = s.routerInsecureTls;
    _lanRouterHostController = TextEditingController(
      text: _baseUrlFromStored(s.internalRouterHost),
    );
    _lanRouterUserController = TextEditingController(
      text: s.internalRouterUser,
    );
    _lanRouterPassController = TextEditingController(
      text: s.internalRouterPassword,
    );
    _wanRouterHostController = TextEditingController(
      text: _baseUrlFromStored(s.routerHost),
    );
    _wanRouterUserController = TextEditingController(text: s.routerUser);
    _wanRouterPassController = TextEditingController(text: s.routerPassword);
    _timeoutController = TextEditingController(
      text: s.requestTimeoutSeconds.toString(),
    );
    for (final controller in _routerControllers) {
      controller.addListener(_handleRouterFieldChanged);
    }
  }

  @override
  void didUpdateWidget(covariant SettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.initialSettings, widget.initialSettings)) return;

    final previous = _savedSettings;
    final latest = widget.initialSettings;
    for (final controller in _routerControllers) {
      controller.removeListener(_handleRouterFieldChanged);
    }
    _syncControllerIfUnchanged(
      _lanRouterHostController,
      _baseUrlFromStored(previous.internalRouterHost),
      _baseUrlFromStored(latest.internalRouterHost),
      normalize: _baseUrlFromStored,
    );
    _syncControllerIfUnchanged(
      _lanRouterUserController,
      previous.internalRouterUser,
      latest.internalRouterUser,
      normalize: (value) => value.trim(),
    );
    _syncControllerIfUnchanged(
      _lanRouterPassController,
      previous.internalRouterPassword,
      latest.internalRouterPassword,
    );
    _syncControllerIfUnchanged(
      _wanRouterHostController,
      _baseUrlFromStored(previous.routerHost),
      _baseUrlFromStored(latest.routerHost),
      normalize: _baseUrlFromStored,
    );
    _syncControllerIfUnchanged(
      _wanRouterUserController,
      previous.routerUser,
      latest.routerUser,
      normalize: (value) => value.trim(),
    );
    _syncControllerIfUnchanged(
      _wanRouterPassController,
      previous.routerPassword,
      latest.routerPassword,
    );
    _syncControllerIfUnchanged(
      _timeoutController,
      previous.requestTimeoutSeconds.toString(),
      latest.requestTimeoutSeconds.toString(),
      normalize: (value) => value.trim(),
    );
    for (final controller in _routerControllers) {
      controller.addListener(_handleRouterFieldChanged);
    }

    _savedSettings = latest;
    if (_themeMode == previous.themeMode) _themeMode = latest.themeMode;
    if (_routerInsecureTls == previous.routerInsecureTls) {
      _routerInsecureTls = latest.routerInsecureTls;
    }
    _hasRouterChanges = _computeHasRouterChanges();
  }

  @override
  void dispose() {
    for (final controller in _routerControllers) {
      controller.removeListener(_handleRouterFieldChanged);
      controller.dispose();
    }
    super.dispose();
  }

  bool _computeHasRouterChanges() {
    return _baseUrlFromStored(_lanRouterHostController.text) !=
            _baseUrlFromStored(_savedSettings.internalRouterHost) ||
        _lanRouterUserController.text.trim() !=
            _savedSettings.internalRouterUser ||
        _lanRouterPassController.text !=
            _savedSettings.internalRouterPassword ||
        _baseUrlFromStored(_wanRouterHostController.text) !=
            _baseUrlFromStored(_savedSettings.routerHost) ||
        _wanRouterUserController.text.trim() != _savedSettings.routerUser ||
        _wanRouterPassController.text != _savedSettings.routerPassword ||
        _timeoutController.text.trim() !=
            _savedSettings.requestTimeoutSeconds.toString();
  }

  void _handleRouterFieldChanged() {
    final dirty = _computeHasRouterChanges();
    if ((dirty != _hasRouterChanges || _routerSaveError != null) && mounted) {
      setState(() {
        _hasRouterChanges = dirty;
        _routerSaveError = null;
      });
    }
  }

  void _cancelRouterChanges() {
    final s = _savedSettings;
    _lanRouterHostController.text = _baseUrlFromStored(s.internalRouterHost);
    _lanRouterUserController.text = s.internalRouterUser;
    _lanRouterPassController.text = s.internalRouterPassword;
    _wanRouterHostController.text = _baseUrlFromStored(s.routerHost);
    _wanRouterUserController.text = s.routerUser;
    _wanRouterPassController.text = s.routerPassword;
    _timeoutController.text = s.requestTimeoutSeconds.toString();
    setState(() {
      _hasRouterChanges = false;
      _timeoutError = null;
      _lanRouterHostError = null;
      _wanRouterHostError = null;
      _saveError = null;
      _routerSaveError = null;
    });
  }

  Future<void> _autoSaveSetting({
    AppThemeMode? themeMode,
    bool? routerInsecureTls,
  }) async {
    if (!widget.settingsReady) return;
    final previous = _savedSettings;
    final updated = previous.copyWith(
      themeMode: themeMode,
      routerInsecureTls: routerInsecureTls,
    );
    final seq = ++_autoSaveSeq;
    setState(() {
      _savedSettings = updated;
      _themeMode = updated.themeMode;
      _routerInsecureTls = updated.routerInsecureTls;
      _saveError = null;
    });
    if (themeMode != null) {
      widget.onThemeModeChanged?.call(themeMode);
    }
    try {
      final saver = widget.onAutoSave ?? widget.onSave;
      await saver(updated);
    } catch (error) {
      if (mounted && seq == _autoSaveSeq) {
        setState(() {
          _savedSettings = previous;
          _themeMode = previous.themeMode;
          _routerInsecureTls = previous.routerInsecureTls;
          _saveError = 'Could not save settings: $error';
        });
        if (themeMode != null) {
          widget.onThemeModeChanged?.call(previous.themeMode);
        }
      }
    }
  }

  Future<void> _saveRouterChanges() async {
    if (!widget.settingsReady) return;
    final parsedTimeout = int.tryParse(_timeoutController.text.trim());
    final rawLanRouterHost = _lanRouterHostController.text.trim();
    final rawWanRouterHost = _wanRouterHostController.text.trim();

    final timeoutErr =
        (parsedTimeout == null || parsedTimeout < 1 || parsedTimeout > 60)
        ? '1–60s'
        : null;
    final lanRouterHostErr =
        rawLanRouterHost.isNotEmpty && !isValidRouterUrl(rawLanRouterHost)
        ? 'Include http:// or https:// (e.g. http://192.168.1.1)'
        : null;
    final wanRouterHostErr =
        rawWanRouterHost.isNotEmpty && !isValidRouterUrl(rawWanRouterHost)
        ? 'Include http:// or https:// (e.g. http://192.168.1.1)'
        : null;

    setState(() {
      _timeoutError = timeoutErr;
      _lanRouterHostError = lanRouterHostErr;
      _wanRouterHostError = wanRouterHostErr;
      _saveError = null;
      _routerSaveError = null;
      if (lanRouterHostErr != null) {
        _editingLanRouter = true;
      } else if (wanRouterHostErr != null) {
        _editingLanRouter = false;
      }
    });

    if (timeoutErr != null ||
        lanRouterHostErr != null ||
        wanRouterHostErr != null) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      final updated = _savedSettings.copyWith(
        routerHost: _routerUrlWithUbus(rawWanRouterHost),
        routerUbusPath: '/ubus',
        routerUser: _wanRouterUserController.text.trim(),
        routerPassword: _wanRouterPassController.text,
        internalRouterHost: _routerUrlWithUbus(rawLanRouterHost),
        internalRouterUser: _lanRouterUserController.text.trim(),
        internalRouterPassword: _lanRouterPassController.text,
        requestTimeoutSeconds: parsedTimeout!,
      );
      await widget.onSave(updated);
      if (mounted) {
        setState(() {
          _savedSettings = updated;
          _hasRouterChanges = _computeHasRouterChanges();
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _routerSaveError = 'Could not save settings: $error');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _closePage() {
    final onClose = widget.onClose;
    if (onClose != null) {
      onClose();
      return;
    }
    Navigator.of(context).pop();
  }

  String _baseUrlFromStored(String value) => value
      .trim()
      .replaceFirst(RegExp(r'/ubus/?$'), '')
      .replaceFirst(RegExp(r'/$'), '');

  String _routerUrlWithUbus(String value) {
    final baseUrl = _baseUrlFromStored(value);
    return baseUrl.isEmpty ? '' : '$baseUrl/ubus';
  }

  Future<void> _checkForUpdates() async {
    setState(() => _isCheckingForUpdates = true);
    try {
      await widget.onCheckForUpdates();
    } finally {
      if (mounted) setState(() => _isCheckingForUpdates = false);
    }
  }

  Future<void> _exportDevices() async {
    final repository = widget.deviceRepository;
    if (repository == null || _activeDeviceTransfer != null) return;
    setState(() {
      _activeDeviceTransfer = _DeviceTransferAction.export;
      _deviceTransferNotice = null;
    });
    try {
      final devices = await repository.loadDevices();
      final exported = await DeviceTransferService().exportDevices(devices);
      if (mounted && exported) {
        setState(() {
          _deviceTransferNotice =
              'Exported ${devices.length} saved device${devices.length == 1 ? '' : 's'}.';
          _deviceTransferNoticeIsError = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _deviceTransferNotice =
              'Could not export devices: ${_transferErrorText(error)}';
          _deviceTransferNoticeIsError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _activeDeviceTransfer = null);
    }
  }

  Future<void> _importDevices() async {
    final repository = widget.deviceRepository;
    if (repository == null || _activeDeviceTransfer != null) return;
    setState(() {
      _activeDeviceTransfer = _DeviceTransferAction.import;
      _deviceTransferNotice = null;
    });
    try {
      final imported = await DeviceTransferService().importDevices();
      if (!mounted || imported == null) return;
      final existing = await repository.loadDevices();
      final replace = await _chooseDeviceImportMode(
        imported.length,
        existing.length,
      );
      if (!mounted || replace == null) return;
      await DeviceTransferService.applyDevices(
        repository: repository,
        imported: imported,
        replace: replace,
      );
      await widget.onDevicesChanged?.call();
      if (mounted) {
        setState(() {
          _deviceTransferNotice = replace
              ? 'Replaced the saved list with ${imported.length} device${imported.length == 1 ? '' : 's'}.'
              : 'Merged ${imported.length} device${imported.length == 1 ? '' : 's'} by device ID.';
          _deviceTransferNoticeIsError = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _deviceTransferNotice =
              'Could not import devices: ${_transferErrorText(error)}';
          _deviceTransferNoticeIsError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _activeDeviceTransfer = null);
    }
  }

  Future<bool?> _chooseDeviceImportMode(int count, int existingCount) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Import devices'),
        content: Text(
          count == 0
              ? 'The file contains no devices. Merge will leave your saved list unchanged, and Replace all is disabled to protect it.'
              : 'The file contains $count device${count == 1 ? '' : 's'}; you have $existingCount saved. Merge overwrites matching IDs and keeps the other saved devices. Replace all removes devices not in the file.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Merge'),
          ),
          FilledButton(
            onPressed: count == 0
                ? null
                : () => Navigator.of(context).pop(true),
            child: const Text('Replace all'),
          ),
        ],
      ),
    );
  }

  String _transferErrorText(Object error) {
    if (error is FormatException) return error.message;
    if (error is PlatformException && error.message?.isNotEmpty == true) {
      return error.message!;
    }
    return error.toString();
  }

  void _handleDestination(UiNavDestination destination) {
    if (destination == UiNavDestination.settings) return;
    if (widget.onNavigate != null) {
      widget.onNavigate!(destination);
      return;
    }
    if (destination == UiNavDestination.devices) {
      Navigator.of(context).pop();
    }
  }

  Widget _routerProfileFields({
    required Key key,
    required BuildContext context,
    required TextEditingController hostController,
    required TextEditingController userController,
    required TextEditingController passwordController,
    required String? hostError,
    required bool enabled,
    required VoidCallback onHostChanged,
  }) {
    final colors = context.uiColors;
    return Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ResponsiveSettingsPair(
          firstFlex: 3,
          secondFlex: 1,
          first: WolInput(
            controller: hostController,
            label: 'Router Base URL',
            placeholder: 'http://192.168.1.1',
            monospace: true,
            keyboardType: TextInputType.url,
            enabled: enabled,
            textInputAction: TextInputAction.next,
            error: hostError,
            onChanged: (_) => onHostChanged(),
          ),
          second: WolInput(
            controller: _timeoutController,
            label: 'Timeout (s)',
            placeholder: '10',
            monospace: true,
            keyboardType: TextInputType.number,
            enabled: enabled,
            textInputAction: TextInputAction.next,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            error: _timeoutError,
            onChanged: (_) {
              if (_timeoutError != null) {
                setState(() => _timeoutError = null);
              }
            },
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text(
            'The /ubus endpoint is added automatically.',
            style: TextStyle(fontSize: 12, color: colors.textTertiary),
          ),
        ),
        const SizedBox(height: 14),
        _ResponsiveSettingsPair(
          firstFlex: 1,
          secondFlex: 1,
          first: WolInput(
            controller: userController,
            label: 'Username',
            placeholder: 'admin',
            monospace: true,
            enabled: enabled,
            textInputAction: TextInputAction.next,
          ),
          second: WolInput(
            controller: passwordController,
            label: 'Password',
            placeholder: '••••••••',
            obscureText: true,
            enabled: enabled,
            textInputAction: TextInputAction.done,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.uiColors;

    return Scaffold(
      backgroundColor: colors.canvas,
      resizeToAvoidBottomInset: !widget.embedded,
      body: LayoutBuilder(
        builder: (context, outerConstraints) {
          final hasRailOrSidebar = widget.showBackButton == null
              ? outerConstraints.maxWidth >= UiBreakpoints.tablet
              : !widget.showBackButton!;

          final pageContent = LayoutBuilder(
            builder: (context, constraints) {
              final height = constraints.maxHeight;
              final isCompact = height < UiBreakpoints.shortWindow;
              final horizontalPadding = hasRailOrSidebar ? 32.0 : 16.0;

              return UiCollapsibleBody(
                maxWidth: UiSpacing.formMaxWidth,
                horizontalPadding: horizontalPadding,
                compact: isCompact,
                showBackButton: widget.showBackButton ?? !hasRailOrSidebar,
                onBack: _isSaving ? null : _closePage,
                title: 'Settings',
                subtitle: 'Configure theme, router profiles, device backup, and updates.',
                children: [
                  if (!widget.settingsReady) ...[
                    UiInfoBanner(
                      message:
                          widget.settingsLoadError ?? 'Loading saved settings…',
                      icon: widget.settingsLoadError == null
                          ? Icons.hourglass_top_rounded
                          : Icons.error_outline_rounded,
                      isError: widget.settingsLoadError != null,
                    ),
                    const SizedBox(height: 16),
                  ],
                  const UiSectionHeader(
                    title: 'Theme',
                    subtitle:
                        'Follow your device setting or choose Dark or Light.',
                  ),
                  UiCard(
                    child: UiSegmentedControl<AppThemeMode>(
                      value: _themeMode,
                      enabled: widget.settingsReady,
                      onChanged: (val) => _autoSaveSetting(themeMode: val),
                      options: const [
                        UiSegmentOption(
                          value: AppThemeMode.system,
                          label: 'Device',
                          icon: Icons.brightness_auto_rounded,
                        ),
                        UiSegmentOption(
                          value: AppThemeMode.dark,
                          label: 'Dark',
                          icon: Icons.dark_mode_rounded,
                        ),
                        UiSegmentOption(
                          value: AppThemeMode.light,
                          label: 'Light',
                          icon: Icons.light_mode_rounded,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const UiSectionHeader(
                    title: 'Router integration',
                    subtitle: 'Each device uses the router profile matching its LAN or WAN scope.',
                  ),
                  UiCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        UiSegmentedControl<bool>(
                          value: _editingLanRouter,
                          enabled: widget.settingsReady,
                          onChanged: (val) =>
                              setState(() => _editingLanRouter = val),
                          options: const [
                            UiSegmentOption(value: true, label: 'LAN'),
                            UiSegmentOption(value: false, label: 'WAN'),
                          ],
                        ),
                        const SizedBox(height: 16),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 160),
                          child: _editingLanRouter
                              ? _routerProfileFields(
                                  key: const ValueKey('lan'),
                                  context: context,
                                  hostController: _lanRouterHostController,
                                  userController: _lanRouterUserController,
                                  passwordController: _lanRouterPassController,
                                  hostError: _lanRouterHostError,
                                  enabled: widget.settingsReady && !_isSaving,
                                  onHostChanged: () {
                                    if (_lanRouterHostError != null) {
                                      setState(
                                        () => _lanRouterHostError = null,
                                      );
                                    }
                                  },
                                )
                              : _routerProfileFields(
                                  key: const ValueKey('wan'),
                                  context: context,
                                  hostController: _wanRouterHostController,
                                  userController: _wanRouterUserController,
                                  passwordController: _wanRouterPassController,
                                  hostError: _wanRouterHostError,
                                  enabled: widget.settingsReady && !_isSaving,
                                  onHostChanged: () {
                                    if (_wanRouterHostError != null) {
                                      setState(
                                        () => _wanRouterHostError = null,
                                      );
                                    }
                                  },
                                ),
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 160),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: (_hasRouterChanges || _isSaving)
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Divider(
                                        height: 1,
                                        thickness: 1,
                                        color: colors.divider,
                                      ),
                                      const SizedBox(height: 14),
                                      LayoutBuilder(
                                        builder: (context, actionConstraints) {
                                          final cancelButton = WolButton(
                                            variant: WolButtonVariant.secondary,
                                            onPressed:
                                                !_isSaving &&
                                                    widget.settingsReady
                                                ? _cancelRouterChanges
                                                : null,
                                            child: const Text('Cancel'),
                                          );
                                          final saveButton = WolButton(
                                            isLoading: _isSaving,
                                            onPressed: widget.settingsReady
                                                ? _saveRouterChanges
                                                : null,
                                            child: const Text('Save'),
                                          );
                                          final errorMessage = _routerSaveError;
                                          final error = errorMessage == null
                                              ? null
                                              : Row(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Icon(
                                                      Icons
                                                          .error_outline_rounded,
                                                      size: 18,
                                                      color: colors.danger,
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                      child: Text(
                                                        errorMessage,
                                                        style: TextStyle(
                                                          color: colors.danger,
                                                          fontSize: 13,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                );
                                          if (error != null &&
                                              actionConstraints.maxWidth <
                                                  460) {
                                            return Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                error,
                                                const SizedBox(height: 10),
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: cancelButton,
                                                    ),
                                                    const SizedBox(width: 10),
                                                    Expanded(child: saveButton),
                                                  ],
                                                ),
                                              ],
                                            );
                                          }
                                          return Row(
                                            children: [
                                              if (error != null) ...[
                                                Expanded(child: error),
                                                const SizedBox(width: 12),
                                              ],
                                              const Spacer(),
                                              cancelButton,
                                              const SizedBox(width: 10),
                                              saveButton,
                                            ],
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const UiSectionHeader(title: 'Security'),
                  UiGroupedCard(
                    children: [
                      UiListRow(
                        leadingIcon: Icons.verified_user_outlined,
                        title: 'Allow self-signed HTTPS certificates',
                        subtitle: 'Enable only for trusted local router HTTPS without a CA cert.',
                        onTap: widget.settingsReady
                            ? () => _autoSaveSetting(
                                routerInsecureTls: !_routerInsecureTls,
                              )
                            : null,
                        trailing: UiSwitch(
                          value: _routerInsecureTls,
                          semanticsLabel:
                              'Allow self-signed HTTPS certificates',
                          onChanged: widget.settingsReady
                              ? (val) =>
                                    _autoSaveSetting(routerInsecureTls: val)
                              : null,
                        ),
                      ),
                    ],
                  ),
                  if (widget.showDeviceTransfer &&
                      widget.deviceRepository != null) ...[
                    const SizedBox(height: 20),
                    const UiSectionHeader(
                      title: 'Device backup',
                      subtitle:
                          'Move saved device configurations between installs.',
                    ),
                    UiGroupedCard(
                      children: [
                        UiListRow(
                          leadingIcon: Icons.file_upload_outlined,
                          title: 'Export devices',
                          subtitle: 'Save your devices as a JSON file.',
                          onTap: _activeDeviceTransfer == null
                              ? _exportDevices
                              : null,
                          trailing: WolButton(
                            variant: WolButtonVariant.secondary,
                            size: WolButtonSize.sm,
                            onPressed: _activeDeviceTransfer == null
                                ? _exportDevices
                                : null,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 44),
                              child: Center(
                                widthFactor: 1.0,
                                heightFactor: 1.0,
                                child:
                                    _activeDeviceTransfer ==
                                        _DeviceTransferAction.export
                                    ? SizedBox.square(
                                        dimension: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: colors.textSecondary,
                                        ),
                                      )
                                    : const Text('Export'),
                              ),
                            ),
                          ),
                        ),
                        UiListRow(
                          leadingIcon: Icons.file_download_outlined,
                          title: 'Import devices',
                          subtitle:
                              'Merge by device ID or replace the saved list.',
                          onTap: _activeDeviceTransfer == null
                              ? _importDevices
                              : null,
                          trailing: WolButton(
                            variant: WolButtonVariant.secondary,
                            size: WolButtonSize.sm,
                            onPressed: _activeDeviceTransfer == null
                                ? _importDevices
                                : null,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 44),
                              child: Center(
                                widthFactor: 1.0,
                                heightFactor: 1.0,
                                child:
                                    _activeDeviceTransfer ==
                                        _DeviceTransferAction.import
                                    ? SizedBox.square(
                                        dimension: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: colors.textSecondary,
                                        ),
                                      )
                                    : const Text('Import'),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_deviceTransferNotice != null) ...[
                      const SizedBox(height: 10),
                      UiInfoBanner(
                        message: _deviceTransferNotice!,
                        icon: _deviceTransferNoticeIsError
                            ? Icons.error_outline_rounded
                            : Icons.check_circle_outline_rounded,
                        isError: _deviceTransferNoticeIsError,
                      ),
                    ],
                  ],
                  if (widget.showUpdateChecker) ...[
                    const SizedBox(height: 20),
                    const UiSectionHeader(title: 'Updates'),
                    UiGroupedCard(
                      children: [
                        UiListRow(
                          leadingIcon: Icons.system_update_alt_rounded,
                          title: 'Check for Updates',
                          subtitle:
                              'Look for newer Android releases on GitHub.',
                          onTap: _isCheckingForUpdates
                              ? null
                              : _checkForUpdates,
                          trailing: WolButton(
                            variant: WolButtonVariant.secondary,
                            size: WolButtonSize.sm,
                            onPressed: _isCheckingForUpdates
                                ? null
                                : _checkForUpdates,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 44),
                              child: Center(
                                widthFactor: 1.0,
                                heightFactor: 1.0,
                                child: _isCheckingForUpdates
                                    ? SizedBox.square(
                                        dimension: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: colors.textSecondary,
                                        ),
                                      )
                                    : const Text('Check'),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),
                  const UiSectionHeader(title: 'About'),
                  UiGroupedCard(
                    children: [
                      UiListRow(
                        leadingIcon: Icons.info_outline_rounded,
                        title: 'Application version',
                        trailing: FutureBuilder<String?>(
                          future: _appVersion,
                          builder: (context, snapshot) => Text(
                            snapshot.data == null
                                ? 'Version unavailable'
                                : 'v${snapshot.data}',
                            style: AppTypography.mono(
                              fontSize: 12.5,
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_saveError != null) ...[
                    const SizedBox(height: 16),
                    UiInfoBanner(
                      message: _saveError!,
                      icon: Icons.error_outline_rounded,
                      isError: true,
                    ),
                  ],
                ],
              );
            },
          );
          if (widget.embedded) return pageContent;

          return UiNavShell(
            currentDestination: UiNavDestination.settings,
            onDestinationSelected: _handleDestination,
            showMobileBottomNav: false,
            child: pageContent,
          );
        },
      ),
    );
  }
}

class _ResponsiveSettingsPair extends StatelessWidget {
  const _ResponsiveSettingsPair({
    required this.first,
    required this.second,
    this.firstFlex = 1,
    this.secondFlex = 1,
  });

  final Widget first;
  final Widget second;
  final int firstFlex;
  final int secondFlex;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 420) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [first, const SizedBox(height: 14), second],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: firstFlex, child: first),
            const SizedBox(width: 12),
            Expanded(flex: secondFlex, child: second),
          ],
        );
      },
    );
  }
}
