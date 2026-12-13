import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/app_settings.dart';
import '../theme/app_theme.dart';
import '../utils/network_validators.dart';
import 'wol_button.dart';
import 'wol_input.dart';
import 'wol_modal.dart';

Future<void> showSettingsModal({
  required BuildContext context,
  required AppSettings initialSettings,
  required Future<void> Function(AppSettings updated) onSave,
}) async {
  await showWolModal<void>(
    context: context,
    barrierLabel: 'Close settings',
    builder: (_) =>
        _SettingsDialog(initialSettings: initialSettings, onSave: onSave),
  );
}

class _SettingsDialog extends StatefulWidget {
  const _SettingsDialog({required this.initialSettings, required this.onSave});

  final AppSettings initialSettings;
  final Future<void> Function(AppSettings updated) onSave;

  @override
  State<_SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<_SettingsDialog> {
  late bool _syncArpWithWake;
  late bool _internalNetwork;
  late bool _routerInsecureTls;
  late bool _showRouterSection;
  bool _isSaving = false;
  late String _lanRouterHost;
  late String _lanRouterUser;
  late String _lanRouterPassword;
  late String _wanRouterHost;
  late String _wanRouterUser;
  late String _wanRouterPassword;

  late final TextEditingController _defaultPortController;
  late final TextEditingController _defaultCountController;
  late final TextEditingController _routerHostController;
  late final TextEditingController _ubusPathController;
  late final TextEditingController _routerUserController;
  late final TextEditingController _routerPassController;
  late final TextEditingController _timeoutController;

  String? _portError;
  String? _countError;
  String? _timeoutError;
  String? _routerHostError;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    final s = widget.initialSettings;
    _syncArpWithWake = s.syncArpWithWake;
    _internalNetwork = s.internalNetwork;
    _routerInsecureTls = s.routerInsecureTls;
    _showRouterSection = s.syncArpWithWake;
    _lanRouterHost = s.internalRouterHost;
    _lanRouterUser = s.internalRouterUser;
    _lanRouterPassword = s.internalRouterPassword;
    _wanRouterHost = s.routerHost;
    _wanRouterUser = s.routerUser;
    _wanRouterPassword = s.routerPassword;

    _defaultPortController = TextEditingController(
      text: s.defaultPort.toString(),
    );
    _defaultCountController = TextEditingController(
      text: s.defaultPacketCount.toString(),
    );
    _routerHostController = TextEditingController(text: s.activeRouterHost);
    _ubusPathController = TextEditingController(text: s.routerUbusPath);
    _routerUserController = TextEditingController(text: s.activeRouterUser);
    _routerPassController = TextEditingController(text: s.activeRouterPassword);
    _timeoutController = TextEditingController(
      text: s.requestTimeoutSeconds.toString(),
    );
  }

  @override
  void dispose() {
    _defaultPortController.dispose();
    _defaultCountController.dispose();
    _routerHostController.dispose();
    _ubusPathController.dispose();
    _routerUserController.dispose();
    _routerPassController.dispose();
    _timeoutController.dispose();
    super.dispose();
  }

  Future<void> _saveAndClose() async {
    final parsedPort = int.tryParse(_defaultPortController.text.trim());
    final parsedCount = int.tryParse(_defaultCountController.text.trim());
    final parsedTimeout = int.tryParse(_timeoutController.text.trim());
    final rawRouterHost = _routerHostController.text.trim();

    final portErr = !validatePort(parsedPort) ? 'Port 1–65535' : null;
    final countErr = !validatePacketCount(parsedCount) ? 'Count 1–100' : null;
    final timeoutErr =
        (parsedTimeout == null || parsedTimeout < 1 || parsedTimeout > 60)
        ? '1–60s'
        : null;
    final routerHostErr =
        rawRouterHost.isNotEmpty && !isValidRouterUrl(rawRouterHost)
        ? 'Include http:// or https:// (e.g. http://192.168.1.1)'
        : null;

    setState(() {
      _portError = portErr;
      _countError = countErr;
      _timeoutError = timeoutErr;
      _routerHostError = routerHostErr;
      if (timeoutErr != null || routerHostErr != null) {
        _showRouterSection = true;
      }
    });

    if (portErr != null ||
        countErr != null ||
        timeoutErr != null ||
        routerHostErr != null) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      final updated = widget.initialSettings.copyWith(
        syncArpWithWake: _syncArpWithWake,
        internalNetwork: _internalNetwork,
        defaultPort: parsedPort!,
        defaultPacketCount: parsedCount!,
        routerHost: _internalNetwork ? _wanRouterHost : rawRouterHost,
        routerUbusPath: _ubusPathController.text.trim().isEmpty
            ? '/ubus'
            : _ubusPathController.text.trim(),
        routerUser: _internalNetwork
            ? _wanRouterUser
            : _routerUserController.text.trim(),
        routerPassword: _internalNetwork
            ? _wanRouterPassword
            : _routerPassController.text,
        internalRouterHost: _internalNetwork ? rawRouterHost : _lanRouterHost,
        internalRouterUser: _internalNetwork
            ? _routerUserController.text.trim()
            : _lanRouterUser,
        internalRouterPassword: _internalNetwork
            ? _routerPassController.text
            : _lanRouterPassword,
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

  void _applyOpenWrtDefaults() {
    setState(() {
      _routerHostController.text = _internalNetwork
          ? 'http://192.168.1.1'
          : 'http://itshuaan.ddns.net';
      _ubusPathController.text = '/ubus';
      _routerUserController.text = _internalNetwork ? 'admin' : 'assist';
      _routerHostError = null;
    });
  }

  void _selectNetwork(bool internal) {
    if (_internalNetwork == internal) return;
    if (_internalNetwork) {
      _lanRouterHost = _routerHostController.text;
      _lanRouterUser = _routerUserController.text;
      _lanRouterPassword = _routerPassController.text;
    } else {
      _wanRouterHost = _routerHostController.text;
      _wanRouterUser = _routerUserController.text;
      _wanRouterPassword = _routerPassController.text;
    }
    setState(() {
      _internalNetwork = internal;
      _routerHostController.text = internal ? _lanRouterHost : _wanRouterHost;
      _routerUserController.text = internal ? _lanRouterUser : _wanRouterUser;
      _routerPassController.text = internal
          ? _lanRouterPassword
          : _wanRouterPassword;
      _routerHostError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return WolModalShell(
      maxWidth: 480,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const WolModalHeader(
            title: 'Settings',
            leadingIcon: Icons.settings_outlined,
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('CONNECTION MODE', style: AppTypography.eyebrow),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _SegmentBtn(
                          label: 'Internal · Wi-Fi/LAN',
                          selected: _internalNetwork,
                          onTap: () => _selectNetwork(true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _SegmentBtn(
                          label: 'External · Internet',
                          selected: !_internalNetwork,
                          onTap: () => _selectNetwork(false),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _internalNetwork
                        ? 'Sends to each device’s saved host and port, using the local router profile.'
                        : 'Uses each device’s saved host and port, plus the external router profile.',
                    style: AppTypography.sans(
                      fontSize: 12,
                      color: AppColors.ash400,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'NEW DEVICE DEFAULTS',
                    style: AppTypography.eyebrow,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: WolInput(
                          controller: _defaultPortController,
                          label: 'Default Port',
                          placeholder: '9',
                          monospace: true,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          error: _portError,
                          onChanged: (_) {
                            if (_portError != null) {
                              setState(() => _portError = null);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: WolInput(
                          controller: _defaultCountController,
                          label: 'Packet Count',
                          placeholder: '1',
                          monospace: true,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          error: _countError,
                          onChanged: (_) {
                            if (_countError != null) {
                              setState(() => _countError = null);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Divider(color: AppColors.graphite800, height: 1),
                  const SizedBox(height: 20),

                  const Text(
                    'NETWORK TROUBLESHOOTING',
                    style: AppTypography.eyebrow,
                  ),
                  const SizedBox(height: 10),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() {
                      _syncArpWithWake = !_syncArpWithWake;
                      if (_syncArpWithWake) _showRouterSection = true;
                    }),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Sync ARP Refresh with Wake',
                                style: AppTypography.sans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.frost,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'On: log in to the selected router, reapply port forwarding, then send the magic packet. Off: send only the magic packet.',
                                style: AppTypography.sans(
                                  fontSize: 12,
                                  color: AppColors.ash400,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        _PillSwitch(
                          value: _syncArpWithWake,
                          semanticsLabel: 'Sync ARP Refresh with Wake',
                          onChanged: (val) => setState(() {
                            _syncArpWithWake = val;
                            if (val) _showRouterSection = true;
                          }),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),
                  const Divider(color: AppColors.graphite800, height: 1),
                  const SizedBox(height: 16),

                  // Collapsible OpenWrt Router Integration section
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setState(
                      () => _showRouterSection = !_showRouterSection,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.graphite950.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.graphite800),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _showRouterSection
                                ? Icons.keyboard_arrow_up
                                : Icons.keyboard_arrow_down,
                            size: 18,
                            color: AppColors.ash400,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _internalNetwork
                                      ? 'INTERNAL ROUTER'
                                      : 'EXTERNAL ROUTER',
                                  style: AppTypography.eyebrow,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Used when Sync ARP Refresh with Wake is on',
                                  style: AppTypography.sans(
                                    fontSize: 11,
                                    color: AppColors.ash500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (_showRouterSection) ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        WolButton(
                          variant: WolButtonVariant.secondary,
                          size: WolButtonSize.sm,
                          onPressed: _applyOpenWrtDefaults,
                          child: const Text('Use Script Defaults'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    WolInput(
                      controller: _routerHostController,
                      label: 'Router Base URL',
                      placeholder: 'http://192.168.1.1',
                      monospace: true,
                      error: _routerHostError,
                      onChanged: (_) {
                        if (_routerHostError != null) {
                          setState(() => _routerHostError = null);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 2,
                          child: WolInput(
                            controller: _ubusPathController,
                            label: 'ubus Path',
                            placeholder: '/ubus',
                            monospace: true,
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
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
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
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: WolInput(
                            controller: _routerUserController,
                            label: 'Username',
                            placeholder: 'admin',
                            monospace: true,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: WolInput(
                            controller: _routerPassController,
                            label: 'Password',
                            placeholder: '••••••••',
                            obscureText: true,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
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
            children: [
              WolButton(
                variant: WolButtonVariant.ghost,
                onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              WolButton(
                isLoading: _isSaving,
                onPressed: _saveAndClose,
                child: const Text('Save Settings'),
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

class _SegmentBtn extends StatelessWidget {
  const _SegmentBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 38,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10),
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
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.sans(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? AppColors.busbar400 : AppColors.ash400,
          ),
        ),
      ),
    );
  }
}
