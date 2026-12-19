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
  required Future<void> Function() onCheckForUpdates,
  required bool showUpdateChecker,
  ValueChanged<OneUiNavDestination>? onNavigate,
}) async {
  await Navigator.of(context).push<void>(
    OneUiPageRoute<void>(
      builder: (_) => SettingsPage(
        initialSettings: initialSettings,
        onSave: onSave,
        onCheckForUpdates: onCheckForUpdates,
        showUpdateChecker: showUpdateChecker,
        onNavigate: onNavigate,
      ),
    ),
  );
}

/// Dedicated Samsung One UI-inspired page for router profiles, security,
/// and app updates.
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.initialSettings,
    required this.onSave,
    required this.onCheckForUpdates,
    required this.showUpdateChecker,
    this.onNavigate,
  });

  final AppSettings initialSettings;
  final Future<void> Function(AppSettings updated) onSave;
  final Future<void> Function() onCheckForUpdates;
  final bool showUpdateChecker;
  final ValueChanged<OneUiNavDestination>? onNavigate;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late bool _editingLanRouter;
  late bool _routerInsecureTls;
  bool _isSaving = false;
  bool _isCheckingForUpdates = false;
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

  @override
  void initState() {
    super.initState();
    _appVersion = AppUpdateService()
        .getInstalledVersion()
        .then<String?>((version) => version)
        .catchError((_) => null);
    final s = widget.initialSettings;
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
  }

  @override
  void dispose() {
    _lanRouterHostController.dispose();
    _lanRouterUserController.dispose();
    _lanRouterPassController.dispose();
    _wanRouterHostController.dispose();
    _wanRouterUserController.dispose();
    _wanRouterPassController.dispose();
    _timeoutController.dispose();
    super.dispose();
  }

  Future<void> _saveAndClose() async {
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
    });

    if (timeoutErr != null ||
        lanRouterHostErr != null ||
        wanRouterHostErr != null) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      final updated = widget.initialSettings.copyWith(
        routerHost: _routerUrlWithUbus(rawWanRouterHost),
        routerUbusPath: '/ubus',
        routerUser: _wanRouterUserController.text.trim(),
        routerPassword: _wanRouterPassController.text,
        internalRouterHost: _routerUrlWithUbus(rawLanRouterHost),
        internalRouterUser: _lanRouterUserController.text.trim(),
        internalRouterPassword: _lanRouterPassController.text,
        routerInsecureTls: _routerInsecureTls,
        requestTimeoutSeconds: parsedTimeout!,
      );
      await widget.onSave(updated);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(() => _saveError = 'Could not save settings: $error');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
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
      body: LayoutBuilder(
        builder: (context, outerConstraints) {
          final hasRailOrSidebar =
              outerConstraints.maxWidth >= OneUiBreakpoints.tablet;

          return OneUiNavShell(
            currentDestination: OneUiNavDestination.settings,
            onDestinationSelected: _handleDestination,
            showMobileBottomNav: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final height = constraints.maxHeight;
                final isCompact = height < OneUiBreakpoints.shortWindow;
                final horizontalPadding = hasRailOrSidebar ? 32.0 : 16.0;

                return Column(
                  children: [
                    Expanded(
                      child: OneUiCollapsibleBody(
                        maxWidth: OneUiSpacing.formMaxWidth,
                        horizontalPadding: horizontalPadding,
                        compact: isCompact,
                        showBackButton: !hasRailOrSidebar,
                        onBack: _isSaving
                            ? null
                            : () => Navigator.of(context).pop(),
                        title: 'Settings',
                        subtitle: 'Configure OpenWrt router profiles and app updates.',
                        children: [
                          const OneUiSectionHeader(
                            title: 'Router integration',
                            subtitle: 'Each device uses the router profile matching its LAN or WAN scope.',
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
                                    OneUiSegmentOption(
                                      value: true,
                                      label: 'LAN',
                                    ),
                                    OneUiSegmentOption(
                                      value: false,
                                      label: 'WAN',
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 160),
                                  child: _editingLanRouter
                                      ? _routerProfileFields(
                                          key: const ValueKey('lan'),
                                          context: context,
                                          hostController:
                                              _lanRouterHostController,
                                          userController:
                                              _lanRouterUserController,
                                          passwordController:
                                              _lanRouterPassController,
                                          hostError: _lanRouterHostError,
                                          onHostChanged: () {
                                            if (_lanRouterHostError != null) {
                                              setState(
                                                () =>
                                                    _lanRouterHostError = null,
                                              );
                                            }
                                          },
                                        )
                                      : _routerProfileFields(
                                          key: const ValueKey('wan'),
                                          context: context,
                                          hostController:
                                              _wanRouterHostController,
                                          userController:
                                              _wanRouterUserController,
                                          passwordController:
                                              _wanRouterPassController,
                                          hostError: _wanRouterHostError,
                                          onHostChanged: () {
                                            if (_wanRouterHostError != null) {
                                              setState(
                                                () =>
                                                    _wanRouterHostError = null,
                                              );
                                            }
                                          },
                                        ),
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
                                subtitle: 'Enable only for trusted local router HTTPS without a CA cert.',
                                onTap: () => setState(
                                  () =>
                                      _routerInsecureTls = !_routerInsecureTls,
                                ),
                                trailing: OneUiSwitch(
                                  value: _routerInsecureTls,
                                  semanticsLabel:
                                      'Allow self-signed HTTPS certificates',
                                  onChanged: (val) =>
                                      setState(() => _routerInsecureTls = val),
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
                                      constraints: const BoxConstraints(
                                        minWidth: 44,
                                      ),
                                      child: Center(
                                        widthFactor: 1.0,
                                        heightFactor: 1.0,
                                        child: _isCheckingForUpdates
                                            ? SizedBox.square(
                                                dimension: 16,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color:
                                                          colors.textSecondary,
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
                      ),
                    ),
                    OneUiBottomActionBar(
                      children: [
                        WolButton(
                          variant: WolButtonVariant.secondary,
                          onPressed: _isSaving
                              ? null
                              : () => Navigator.of(context).pop(),
                          child: const Text('Cancel'),
                        ),
                        WolButton(
                          isLoading: _isSaving,
                          onPressed: _saveAndClose,
                          child: const Text('Save'),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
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
