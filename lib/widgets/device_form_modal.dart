import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/app_settings.dart';
import '../models/device.dart';
import '../models/wake_mode.dart';
import '../theme/app_theme.dart';
import '../utils/mac_utils.dart';
import '../utils/network_validators.dart';
import 'wol_button.dart';
import 'wol_input.dart';

class DeviceFormData {
  const DeviceFormData({
    required this.name,
    required this.macAddress,
    required this.host,
    required this.port,
    this.internalPort,
    required this.packetCount,
    required this.wakeMode,
  });

  final String name;
  final String macAddress;
  final String host;
  final int port;
  final int? internalPort;
  final int packetCount;
  final WakeMode wakeMode;
}

/// Replicates docs/wol-client/src/components/features/DeviceFormModal.jsx
/// while preserving wake-pc.sh parameters (count, mode, LAN preset, internal/external port).
Future<void> showDeviceFormModal({
  required BuildContext context,
  Device? initialDevice,
  String? prefillMacAddress,
  String? prefillHost,
  required AppSettings settings,
  required Future<void> Function(DeviceFormData data) onSubmit,
  required ValueChanged<String> onError,
}) async {
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close dialog',
    barrierColor: AppColors.graphite950.withValues(alpha: 0.8),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (_, _, _) => _DeviceFormDialog(
      initialDevice: initialDevice,
      prefillMacAddress: prefillMacAddress,
      prefillHost: prefillHost,
      settings: settings,
      onSubmit: onSubmit,
      onError: onError,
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

class _DeviceFormDialog extends StatefulWidget {
  const _DeviceFormDialog({
    this.initialDevice,
    this.prefillMacAddress,
    this.prefillHost,
    required this.settings,
    required this.onSubmit,
    required this.onError,
  });

  final Device? initialDevice;
  final String? prefillMacAddress;
  final String? prefillHost;
  final AppSettings settings;
  final Future<void> Function(DeviceFormData data) onSubmit;
  final ValueChanged<String> onError;

  @override
  State<_DeviceFormDialog> createState() => _DeviceFormDialogState();
}

class _DeviceFormDialogState extends State<_DeviceFormDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _macController;
  late final TextEditingController _hostController;
  late final TextEditingController _portController;
  late final TextEditingController _internalPortController;
  late final TextEditingController _countController;

  late WakeMode _wakeMode;
  bool _showAdvanced = false;
  bool _isLoading = false;
  String? _nameError;
  String? _macError;
  String? _hostError;
  String? _portError;
  String? _countError;

  bool get _isEditing => widget.initialDevice != null;

  @override
  void initState() {
    super.initState();
    final d = widget.initialDevice;
    _nameController = TextEditingController(text: d?.name ?? '');
    _macController = TextEditingController(
      text: formatMacAddress(d?.macAddress ?? widget.prefillMacAddress ?? ''),
    );
    _hostController = TextEditingController(
      text: d?.host ?? widget.prefillHost ?? '',
    );
    _portController = TextEditingController(
      text: d != null
          ? d.port.toString()
          : (widget.settings.defaultPort != 9
              ? widget.settings.defaultPort.toString()
              : ''),
    );
    _internalPortController = TextEditingController(
      text: d?.internalPort?.toString() ?? '',
    );
    _countController = TextEditingController(
      text: (d?.packetCount ?? widget.settings.defaultPacketCount).toString(),
    );
    _wakeMode = d?.wakeMode ?? widget.settings.defaultWakeMode;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _macController.dispose();
    _hostController.dispose();
    _portController.dispose();
    _internalPortController.dispose();
    _countController.dispose();
    super.dispose();
  }

  void _applyLanPreset() {
    setState(() {
      _hostController.text = '192.168.1.255';
      _portController.text = '9';
      _hostError = null;
      _portError = null;
    });
  }

  Future<void> _handleSubmit() async {
    final name = _nameController.text.trim();
    final mac = _macController.text.trim();
    final rawHost = _hostController.text.trim();
    final host = rawHost.isEmpty ? '255.255.255.255' : normalizeHostInput(rawHost);

    final rawPort = _portController.text.trim();
    final port = rawPort.isEmpty ? widget.settings.defaultPort : int.tryParse(rawPort);

    final rawInternalPort = _internalPortController.text.trim();
    final internalPort =
        rawInternalPort.isEmpty ? null : int.tryParse(rawInternalPort);

    final rawCount = _countController.text.trim();
    final count = rawCount.isEmpty ? 1 : int.tryParse(rawCount);

    setState(() {
      _nameError = name.isEmpty ? 'Device name is required' : null;
      _macError = !validateMac(mac) ? 'Invalid MAC address' : null;
      _hostError = !validateHost(host) ? 'Invalid host or IP' : null;
      _portError = !validatePort(port) ? 'Port 1..65535' : null;
      _countError = !validatePacketCount(count) ? 'Count 1..100' : null;
    });

    if (_macError != null) {
      widget.onError('Invalid MAC address');
      return;
    }
    if (_nameError != null ||
        _hostError != null ||
        _portError != null ||
        _countError != null) {
      return;
    }
    if (rawInternalPort.isNotEmpty && !validatePort(internalPort)) {
      widget.onError('Internal reference port must be 1..65535');
      return;
    }

    setState(() => _isLoading = true);
    try {
      await widget.onSubmit(
        DeviceFormData(
          name: name,
          macAddress: mac.toUpperCase(),
          host: host,
          port: port!,
          internalPort: internalPort,
          packetCount: count!,
          wakeMode: _wakeMode,
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        widget.onError(e.toString());
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Material(
          color: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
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
                    // Modal header
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.graphite850.withValues(alpha: 0.4),
                        border: const Border(
                          bottom: BorderSide(color: AppColors.graphite800),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isEditing ? 'EDIT' : 'REGISTER',
                                style: AppTypography.eyebrow,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _isEditing ? 'Edit Device' : 'New Device',
                                style: AppTypography.sans(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.frost,
                                  height: 1.25,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            tooltip: 'Close dialog',
                            icon: const Icon(
                              Icons.close,
                              size: 20,
                              color: AppColors.ash500,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Form body
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          WolInput(
                            controller: _nameController,
                            label: 'Device Name',
                            placeholder: 'e.g. homelab-nas',
                            error: _nameError,
                            textInputAction: TextInputAction.next,
                          ),
                          const SizedBox(height: 16),
                          WolInput(
                            controller: _macController,
                            label: 'MAC Address',
                            placeholder: '00:11:22:33:44:55',
                            monospace: true,
                            maxLength: 17,
                            error: _macError,
                            inputFormatters: [MacAddressInputFormatter()],
                            textInputAction: TextInputAction.next,
                          ),
                          const SizedBox(height: 16),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: WolInput(
                                  controller: _hostController,
                                  label: 'Host IP',
                                  placeholder: '255.255.255.255',
                                  monospace: true,
                                  error: _hostError,
                                  textInputAction: TextInputAction.next,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: WolInput(
                                  controller: _portController,
                                  label: 'Port',
                                  placeholder:
                                      widget.settings.defaultPort.toString(),
                                  monospace: true,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  error: _portError,
                                  textInputAction: TextInputAction.done,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Leave host and port empty to broadcast to the whole subnet on port 9.',
                            style: AppTypography.sans(
                              fontSize: 12,
                              color: AppColors.ash500,
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Collapsible WoL & Router Options (preserving wake-pc.sh flags)
                          InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () =>
                                setState(() => _showAdvanced = !_showAdvanced),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  Icon(
                                    _showAdvanced
                                        ? Icons.keyboard_arrow_up
                                        : Icons.keyboard_arrow_down,
                                    size: 16,
                                    color: AppColors.ash400,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'TRANSMISSION OPTIONS',
                                    style: AppTypography.eyebrow,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (_showAdvanced) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.graphite950.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppColors.graphite800),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'LAN preset (-i)',
                                        style: AppTypography.sans(
                                          fontSize: 12,
                                          color: AppColors.ash300,
                                        ),
                                      ),
                                      WolButton(
                                        variant: WolButtonVariant.secondary,
                                        size: WolButtonSize.sm,
                                        onPressed: _applyLanPreset,
                                        child: const Text('192.168.1.255:9'),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: WolInput(
                                          controller: _countController,
                                          label: 'Packet Count',
                                          placeholder: '1',
                                          monospace: true,
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                          ],
                                          error: _countError,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: WolInput(
                                          controller: _internalPortController,
                                          label: 'Internal Port',
                                          placeholder: '9',
                                          monospace: true,
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Destination Port above is the UDP port sent by this app (e.g. external WAN port 55559 or LAN port 9). Internal Port is optional reference metadata for router forwarding.',
                                    style: AppTypography.sans(
                                      fontSize: 11,
                                      color: AppColors.ash500,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'WAKE MODE',
                                    style: AppTypography.eyebrow,
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _ModeOptionChip(
                                          label: 'Magic Only',
                                          selected:
                                              _wakeMode == WakeMode.magic,
                                          onTap: () => setState(
                                            () => _wakeMode = WakeMode.magic,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: _ModeOptionChip(
                                          label: 'Full (ubus + WoL)',
                                          selected: _wakeMode == WakeMode.full,
                                          onTap: () => setState(
                                            () => _wakeMode = WakeMode.full,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],

                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.only(top: 16),
                            decoration: const BoxDecoration(
                              border: Border(
                                top: BorderSide(color: AppColors.graphite800),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                WolButton(
                                  variant: WolButtonVariant.ghost,
                                  onPressed: () => Navigator.of(context).pop(),
                                  child: const Text('Cancel'),
                                ),
                                const SizedBox(width: 12),
                                WolButton(
                                  isLoading: _isLoading,
                                  onPressed: _handleSubmit,
                                  child: Text(
                                    _isEditing
                                        ? 'Save Changes'
                                        : 'Register Device',
                                  ),
                                ),
                              ],
                            ),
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

class _ModeOptionChip extends StatelessWidget {
  const _ModeOptionChip({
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
