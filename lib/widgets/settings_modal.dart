import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/app_settings.dart';
import '../models/wake_mode.dart';
import '../theme/app_theme.dart';
import 'wol_button.dart';
import 'wol_input.dart';

/// Replicates docs/wol-client/src/components/features/SettingsModal.jsx
/// plus wake-pc.sh default parameters and optional OpenWrt router ubus settings.
Future<void> showSettingsModal({
  required BuildContext context,
  required AppSettings initialSettings,
  required Future<void> Function(AppSettings updated) onSave,
}) async {
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close modal',
    barrierColor: AppColors.graphite950.withValues(alpha: 0.8),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (_, _, _) => _SettingsDialog(
      initialSettings: initialSettings,
      onSave: onSave,
    ),
    transitionBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: 4 * curved.value,
          sigmaY: 4 * curved.value,
        ),
        child: FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.95, end: 1.0).animate(curved),
            child: Transform.translate(
              offset: Offset(0, (1 - curved.value) * 10),
              child: child,
            ),
          ),
        ),
      );
    },
  );
}

class _SettingsDialog extends StatefulWidget {
  const _SettingsDialog({
    required this.initialSettings,
    required this.onSave,
  });

  final AppSettings initialSettings;
  final Future<void> Function(AppSettings updated) onSave;

  @override
  State<_SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<_SettingsDialog> {
  late bool _syncArpWithWake;
  late WakeMode _defaultWakeMode;
  late bool _routerInsecureTls;

  late final TextEditingController _defaultPortController;
  late final TextEditingController _defaultCountController;
  late final TextEditingController _routerHostController;
  late final TextEditingController _ubusPathController;
  late final TextEditingController _routerUserController;
  late final TextEditingController _routerPassController;
  late final TextEditingController _timeoutController;

  @override
  void initState() {
    super.initState();
    final s = widget.initialSettings;
    _syncArpWithWake = s.syncArpWithWake;
    _defaultWakeMode = s.defaultWakeMode;
    _routerInsecureTls = s.routerInsecureTls;
    _defaultPortController =
        TextEditingController(text: s.defaultPort.toString());
    _defaultCountController =
        TextEditingController(text: s.defaultPacketCount.toString());
    _routerHostController = TextEditingController(text: s.routerHost);
    _ubusPathController = TextEditingController(text: s.routerUbusPath);
    _routerUserController = TextEditingController(text: s.routerUser);
    _routerPassController = TextEditingController(text: s.routerPassword);
    _timeoutController =
        TextEditingController(text: s.requestTimeoutSeconds.toString());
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

  AppSettings _collectSettings() {
    final parsedPort = int.tryParse(_defaultPortController.text.trim()) ?? 9;
    final parsedCount = int.tryParse(_defaultCountController.text.trim()) ?? 1;
    final parsedTimeout = int.tryParse(_timeoutController.text.trim()) ?? 10;

    return widget.initialSettings.copyWith(
      syncArpWithWake: _syncArpWithWake,
      defaultWakeMode: _defaultWakeMode,
      defaultPort: (parsedPort >= 1 && parsedPort <= 65535) ? parsedPort : 9,
      defaultPacketCount:
          (parsedCount >= 1 && parsedCount <= 100) ? parsedCount : 1,
      routerHost: _routerHostController.text.trim(),
      routerUbusPath: _ubusPathController.text.trim().isEmpty
          ? '/ubus'
          : _ubusPathController.text.trim(),
      routerUser: _routerUserController.text.trim(),
      routerPassword: _routerPassController.text,
      routerInsecureTls: _routerInsecureTls,
      requestTimeoutSeconds:
          (parsedTimeout >= 1 && parsedTimeout <= 60) ? parsedTimeout : 10,
    );
  }

  Future<void> _saveAndClose() async {
    await widget.onSave(_collectSettings());
    if (mounted) Navigator.of(context).pop();
  }

  void _applyInternalPreset() {
    setState(() {
      _defaultPortController.text = '9';
      _routerHostController.text = 'http://192.168.1.1';
      _ubusPathController.text = '/ubus';
      _routerUserController.text = 'admin';
    });
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Material(
          color: Colors.transparent,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 448, maxHeight: maxHeight),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.graphite900,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.graphite700),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0xAA000000),
                    blurRadius: 32,
                    offset: Offset(0, 16),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: AppColors.graphite800),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.settings_outlined,
                                size: 20,
                                color: AppColors.ash400,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Settings',
                                style: AppTypography.sans(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.frost,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            tooltip: 'Close modal',
                            icon: const Icon(
                              Icons.close,
                              size: 18,
                              color: AppColors.ash400,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Scrollable Body
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Sync ARP Refresh with Wake toggle
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () async {
                                final next = !_syncArpWithWake;
                                setState(() => _syncArpWithWake = next);
                                await widget.onSave(_collectSettings());
                              },
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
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
                                          'Automatically refresh local network discovery when waking a device. This will hide the manual ARP refresh block.',
                                          style: AppTypography.sans(
                                            fontSize: 12,
                                            color: AppColors.ash400,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  _PillSwitch(
                                    value: _syncArpWithWake,
                                    semanticsLabel: 'Sync ARP Refresh with Wake',
                                    onChanged: (val) async {
                                      setState(() => _syncArpWithWake = val);
                                      await widget.onSave(_collectSettings());
                                    },
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 20),
                            const Divider(color: AppColors.graphite800, height: 1),
                            const SizedBox(height: 20),

                            // Wake-on-LAN & Router (ubus) settings from wake-pc.sh
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Expanded(
                                  child: Text(
                                    'WAKE-ON-LAN & ROUTER',
                                    style: AppTypography.eyebrow,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                WolButton(
                                  variant: WolButtonVariant.secondary,
                                  size: WolButtonSize.sm,
                                  onPressed: _applyInternalPreset,
                                  child: const Text('LAN Preset (-i)'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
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
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'DEFAULT MODE',
                              style: AppTypography.eyebrow,
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: _SegmentBtn(
                                    label: 'Magic Only (-m)',
                                    selected:
                                        _defaultWakeMode == WakeMode.magic,
                                    onTap: () => setState(
                                      () => _defaultWakeMode = WakeMode.magic,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _SegmentBtn(
                                    label: 'Full Chain (-f)',
                                    selected: _defaultWakeMode == WakeMode.full,
                                    onTap: () => setState(
                                      () => _defaultWakeMode = WakeMode.full,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            WolInput(
                              controller: _routerHostController,
                              label: 'Router Base URL (for Full Mode)',
                              placeholder: 'http://192.168.1.1',
                              monospace: true,
                            ),
                            const SizedBox(height: 12),
                            Row(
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
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: WolInput(
                                    controller: _routerUserController,
                                    label: 'Router User',
                                    placeholder: 'admin',
                                    monospace: true,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: WolInput(
                                    controller: _routerPassController,
                                    label: 'Router Password',
                                    placeholder: '••••••••',
                                    obscureText: true,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Allow insecure TLS (-k)',
                                    style: AppTypography.sans(
                                      fontSize: 13,
                                      color: AppColors.ash300,
                                    ),
                                  ),
                                ),
                                _PillSwitch(
                                  value: _routerInsecureTls,
                                  semanticsLabel: 'Allow insecure TLS',
                                  onChanged: (val) =>
                                      setState(() => _routerInsecureTls = val),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Footer
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      decoration: const BoxDecoration(
                        color: AppColors.graphite950,
                        border: Border(
                          top: BorderSide(color: AppColors.graphite800),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          WolButton(
                            onPressed: _saveAndClose,
                            child: const Text('Done'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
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
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? AppColors.busbar500.withValues(alpha: 0.15)
              : AppColors.graphite850,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected ? AppColors.busbar500 : AppColors.graphite700,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.mono(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: selected ? AppColors.busbar400 : AppColors.ash400,
          ),
        ),
      ),
    );
  }
}
