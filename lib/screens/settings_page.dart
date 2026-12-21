import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/app_settings.dart';
import '../services/app_update_service.dart';
import '../theme/app_theme.dart';
import '../utils/network_validators.dart';
import '../widgets/one_ui_components.dart';
import '../widgets/wol_button.dart';
import '../widgets/wol_input.dart';

/// Navigates to the dedicated Settings page.
Future<void> openSettingsPage({
  required BuildContext context,
  required AppSettings initialSettings,
  required Future<void> Function(AppSettings updated) onSave,
  Future<void> Function(AppSettings updated)? onAutoSave,
  required Future<void> Function() onCheckForUpdates,
  required bool showUpdateChecker,
  ValueChanged<AppThemeMode>? onThemeModeChanged,
  ValueChanged<OneUiNavDestination>? onNavigate,
}) async {
  await Navigator.of(context).push<void>(
    OneUiPageRoute<void>(
      builder: (_) => SettingsPage(
        initialSettings: initialSettings,
        onSave: onSave,
        onAutoSave: onAutoSave,
        onCheckForUpdates: onCheckForUpdates,
        showUpdateChecker: showUpdateChecker,
        onThemeModeChanged: onThemeModeChanged,
        onNavigate: onNavigate,
      ),
    ),
  );
}

/// Dedicated Samsung One UI-inspired page for theme, router profiles,
/// security, and app updates.
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.initialSettings,
    required this.onSave,
    this.onAutoSave,
    required this.onCheckForUpdates,
    required this.showUpdateChecker,
    this.onThemeModeChanged,
    this.onNavigate,
    this.embedded = false,
    this.showBackButton,
    this.onClose,
  });

  final AppSettings initialSettings;
  final Future<void> Function(AppSettings updated) onSave;
  final Future<void> Function(AppSettings updated)? onAutoSave;
  final Future<void> Function() onCheckForUpdates;
  final bool showUpdateChecker;
  final ValueChanged<AppThemeMode>? onThemeModeChanged;
  final ValueChanged<OneUiNavDestination>? onNavigate;
  final bool embedded;
  final bool? showBackButton;
  final VoidCallback? onClose;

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
    if (dirty != _hasRouterChanges && mounted) {
      setState(() => _hasRouterChanges = dirty);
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
    });
  }

  Future<void> _autoSaveSetting({
    AppThemeMode? themeMode,
    bool? routerInsecureTls,
  }) async {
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
        setState(() => _saveError = 'Could not save settings: $error');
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

  void _handleDestination(OneUiNavDestination destination) {
    if (destination == OneUiNavDestination.settings) return;
    if (widget.onNavigate != null) {
      widget.onNavigate!(destination);
      return;
    }
    if (destination == OneUiNavDestination.devices) {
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
    required VoidCallback onHostChanged,
  }) {
    final colors = context.oneUi;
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
            textInputAction: TextInputAction.next,
          ),
          second: WolInput(
            controller: passwordController,
            label: 'Password',
            placeholder: '••••••••',
            obscureText: true,
            textInputAction: TextInputAction.done,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;

    return Scaffold(
      backgroundColor: colors.canvas,
      resizeToAvoidBottomInset: !widget.embedded,
      body: LayoutBuilder(
        builder: (context, outerConstraints) {
          final hasRailOrSidebar = widget.showBackButton == null
              ? outerConstraints.maxWidth >= OneUiBreakpoints.tablet
              : !widget.showBackButton!;

          final pageContent = LayoutBuilder(
            builder: (context, constraints) {
              final height = constraints.maxHeight;
              final isCompact = height < OneUiBreakpoints.shortWindow;
              final horizontalPadding = hasRailOrSidebar ? 32.0 : 16.0;

              return OneUiCollapsibleBody(
                maxWidth: OneUiSpacing.formMaxWidth,
                horizontalPadding: horizontalPadding,
                compact: isCompact,
                showBackButton: widget.showBackButton ?? !hasRailOrSidebar,
                onBack: _isSaving ? null : _closePage,
                title: 'Settings',
                subtitle: 'Configure theme, router profiles, and updates.',
                children: [
                  const OneUiSectionHeader(
                    title: 'Theme',
                    subtitle:
                        'Follow your device setting or choose Dark or Light.',
                  ),
                  OneUiCard(
                    child: OneUiSegmentedControl<AppThemeMode>(
                      value: _themeMode,
                      onChanged: (val) => _autoSaveSetting(themeMode: val),
                      options: const [
                        OneUiSegmentOption(
                          value: AppThemeMode.system,
                          label: 'Device',
                          icon: Icons.brightness_auto_rounded,
                        ),
                        OneUiSegmentOption(
                          value: AppThemeMode.dark,
                          label: 'Dark',
                          icon: Icons.dark_mode_rounded,
                        ),
                        OneUiSegmentOption(
                          value: AppThemeMode.light,
                          label: 'Light',
                          icon: Icons.light_mode_rounded,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const OneUiSectionHeader(
                    title: 'Router integration',
                    subtitle:
                        'Each device uses the router profile matching its LAN or WAN scope.',
                  ),
                  OneUiCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        OneUiSegmentedControl<bool>(
                          value: _editingLanRouter,
                          onChanged: (val) =>
                              setState(() => _editingLanRouter = val),
                          options: const [
                            OneUiSegmentOption(value: true, label: 'LAN'),
                            OneUiSegmentOption(value: false, label: 'WAN'),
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
                                            onPressed: _isSaving
                                                ? null
                                                : _cancelRouterChanges,
                                            child: const Text('Cancel'),
                                          );
                                          final saveButton = WolButton(
                                            isLoading: _isSaving,
                                            onPressed: _saveRouterChanges,
                                            child: const Text('Save'),
                                          );
                                          if (actionConstraints.maxWidth <
                                              360) {
                                            return Row(
                                              children: [
                                                Expanded(child: cancelButton),
                                                const SizedBox(width: 10),
                                                Expanded(child: saveButton),
                                              ],
                                            );
                                          }
                                          return Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.end,
                                            children: [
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
                  const OneUiSectionHeader(title: 'Security'),
                  OneUiGroupedCard(
                    children: [
                      OneUiListRow(
                        leadingIcon: Icons.verified_user_outlined,
                        title: 'Allow self-signed HTTPS certificates',
                        subtitle:
                            'Enable only for trusted local router HTTPS without a CA cert.',
                        onTap: () => _autoSaveSetting(
                          routerInsecureTls: !_routerInsecureTls,
                        ),
                        trailing: OneUiSwitch(
                          value: _routerInsecureTls,
                          semanticsLabel:
                              'Allow self-signed HTTPS certificates',
                          onChanged: (val) =>
                              _autoSaveSetting(routerInsecureTls: val),
                        ),
                      ),
                    ],
                  ),
                  if (widget.showUpdateChecker) ...[
                    const SizedBox(height: 20),
                    const OneUiSectionHeader(title: 'Updates'),
                    OneUiGroupedCard(
                      children: [
                        OneUiListRow(
                          leadingIcon: Icons.system_update_alt_rounded,
                          title: 'Check for Updates',
                          subtitle: 'Look for newer Android releases on GitHub.',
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
                  const OneUiSectionHeader(title: 'About'),
                  OneUiGroupedCard(
                    children: [
                      OneUiListRow(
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
                    OneUiInfoBanner(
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

          return OneUiNavShell(
            currentDestination: OneUiNavDestination.settings,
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
