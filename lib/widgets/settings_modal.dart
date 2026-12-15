import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/app_settings.dart';
import '../services/app_update_service.dart';
import '../theme/app_theme.dart';
import '../utils/network_validators.dart';
import 'one_ui_components.dart';
import 'wol_button.dart';
import 'wol_input.dart';
import 'wol_modal.dart';

Future<void> openSettingsPage({
  required BuildContext context,
  required AppSettings initialSettings,
  required Future<void> Function(AppSettings updated) onSave,
  required Future<void> Function() onCheckForUpdates,
  required bool showUpdateChecker,
}) async {
  await Navigator.of(context).push<void>(
    OneUiPageRoute<void>(
      builder: (_) => _SettingsDialog(
        initialSettings: initialSettings,
        onSave: onSave,
        onCheckForUpdates: onCheckForUpdates,
        showUpdateChecker: showUpdateChecker,
      ),
    ),
  );
}

class _SettingsDialog extends StatefulWidget {
  const _SettingsDialog({
    required this.initialSettings,
    required this.onSave,
    required this.onCheckForUpdates,
    required this.showUpdateChecker,
  });

  final AppSettings initialSettings;
  final Future<void> Function(AppSettings updated) onSave;
  final Future<void> Function() onCheckForUpdates;
  final bool showUpdateChecker;

  @override
  State<_SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<_SettingsDialog> {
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

  Widget _routerProfileFields({
    required TextEditingController hostController,
    required TextEditingController userController,
    required TextEditingController passwordController,
    required String? hostError,
    required VoidCallback onHostChanged,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: WolInput(
              controller: hostController,
              label: 'Router Base URL',
              placeholder: 'http://192.168.1.1',
              monospace: true,
              error: hostError,
              onChanged: (_) => onHostChanged(),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: WolInput(
              controller: _timeoutController,
              label: 'Timeout (s)',
              placeholder: '10',
              monospace: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              error: _timeoutError,
              onChanged: (_) {
                if (_timeoutError != null) {
                  setState(() => _timeoutError = null);
                }
              },
            ),
          ),
        ],
      ),
      const SizedBox(height: 4),
      Text(
        'The /ubus endpoint is added automatically.',
        style: AppTypography.sans(fontSize: 11, color: AppColors.ash500),
      ),
      const SizedBox(height: 10),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: WolInput(
              controller: userController,
              label: 'Username',
              placeholder: 'admin',
              monospace: true,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: WolInput(
              controller: passwordController,
              label: 'Password',
              placeholder: '••••••••',
              obscureText: true,
            ),
          ),
        ],
      ),
    ],
  );

  Future<void> _checkForUpdates() async {
    setState(() => _isCheckingForUpdates = true);
    try {
      await widget.onCheckForUpdates();
    } finally {
      if (mounted) setState(() => _isCheckingForUpdates = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return WolModalShell(
      maxWidth: 720,
      fullPage: true,
      child: Column(
        mainAxisSize: MainAxisSize.max,
        children: [
          const WolModalHeader(title: 'Settings', backButton: true),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ROUTER INTEGRATION',
                    style: AppTypography.eyebrow,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Each device uses the router profile matching its LAN or WAN scope.',
                    style: AppTypography.sans(
                      fontSize: 12,
                      color: AppColors.ash400,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _ProfileSegment(
                          label: 'LAN',
                          selected: _editingLanRouter,
                          onTap: () => setState(() => _editingLanRouter = true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ProfileSegment(
                          label: 'WAN',
                          selected: !_editingLanRouter,
                          onTap: () =>
                              setState(() => _editingLanRouter = false),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_editingLanRouter)
                    _routerProfileFields(
                      hostController: _lanRouterHostController,
                      userController: _lanRouterUserController,
                      passwordController: _lanRouterPassController,
                      hostError: _lanRouterHostError,
                      onHostChanged: () {
                        if (_lanRouterHostError != null) {
                          setState(() => _lanRouterHostError = null);
                        }
                      },
                    )
                  else
                    _routerProfileFields(
                      hostController: _wanRouterHostController,
                      userController: _wanRouterUserController,
                      passwordController: _wanRouterPassController,
                      hostError: _wanRouterHostError,
                      onHostChanged: () {
                        if (_wanRouterHostError != null) {
                          setState(() => _wanRouterHostError = null);
                        }
                      },
                    ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(
                      () => _routerInsecureTls = !_routerInsecureTls,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Allow self-signed HTTPS certificates',
                                style: AppTypography.sans(
                                  fontSize: 13,
                                  color: AppColors.ash300,
                                ),
                              ),
                              Text(
                                'Enable only for trusted local router HTTPS without a CA cert.',
                                style: AppTypography.sans(
                                  fontSize: 11,
                                  color: AppColors.ash500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        _PillSwitch(
                          value: _routerInsecureTls,
                          semanticsLabel:
                              'Allow self-signed HTTPS certificates',
                          onChanged: (val) =>
                              setState(() => _routerInsecureTls = val),
                        ),
                      ],
                    ),
                  ),
                  if (widget.showUpdateChecker) ...[
                    const SizedBox(height: 20),
                    const Divider(color: AppColors.graphite800, height: 1),
                    const SizedBox(height: 16),
                    WolButton(
                      variant: WolButtonVariant.secondary,
                      onPressed: _isCheckingForUpdates
                          ? null
                          : _checkForUpdates,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_isCheckingForUpdates)
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          else
                            const Icon(Icons.system_update_alt, size: 16),
                          SizedBox(width: 8),
                          Text('Check for Updates'),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (_saveError != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _saveError!,
                  style: AppTypography.sans(
                    fontSize: 12,
                    color: AppColors.alarm400,
                  ),
                ),
              ),
            ),
          WolModalFooter(
            transparent: true,
            leading: FutureBuilder<String?>(
              future: _appVersion,
              builder: (context, snapshot) => Text(
                snapshot.data == null
                    ? 'Version unavailable'
                    : 'v${snapshot.data}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.mono(
                  fontSize: 11,
                  color: AppColors.ash500,
                ),
              ),
            ),
            children: [
              WolButton(
                variant: WolButtonVariant.ghost,
                onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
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
      ),
    );
  }
}

class _PillSwitch extends StatelessWidget {
  const _PillSwitch({
    required this.value,
    required this.onChanged,
    required this.semanticsLabel,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      label: semanticsLabel,
      child: GestureDetector(
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 44,
          height: 24,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: value ? AppColors.busbar500 : AppColors.graphite700,
            borderRadius: BorderRadius.circular(999),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 20,
              height: 20,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 2,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileSegment extends StatelessWidget {
  const _ProfileSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(8),
    onTap: onTap,
    child: Container(
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected
            ? AppColors.busbar500.withValues(alpha: 0.15)
            : AppColors.graphite850,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: selected ? AppColors.busbar500 : AppColors.graphite700,
        ),
      ),
      child: Text(
        label,
        style: AppTypography.sans(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: selected ? AppColors.busbar400 : AppColors.ash400,
        ),
      ),
    ),
  );
}
