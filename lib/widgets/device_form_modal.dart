import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/app_settings.dart';
import '../models/device.dart';
import '../theme/app_theme.dart';
import '../utils/mac_utils.dart';
import '../utils/network_validators.dart';
import 'one_ui_components.dart';
import 'wol_button.dart';
import 'wol_input.dart';
import 'wol_modal.dart';

class DeviceFormData {
  const DeviceFormData({
    required this.name,
    required this.macAddress,
    required this.host,
    required this.port,
    this.internalPort,
    required this.packetCount,
    required this.internalNetwork,
  });

  final String name;
  final String macAddress;
  final String host;
  final int port;
  final int? internalPort;
  final int packetCount;
  final bool internalNetwork;
}

Future<void> openDeviceFormPage({
  required BuildContext context,
  Device? initialDevice,
  String? prefillMacAddress,
  String? prefillHost,
  String? prefillDiscoveredIp,
  required AppSettings settings,
  required Future<void> Function(DeviceFormData data) onSubmit,
  required ValueChanged<String> onError,
}) async {
  await Navigator.of(context).push<void>(
    OneUiPageRoute<void>(
      builder: (_) => _DeviceFormDialog(
        initialDevice: initialDevice,
        prefillMacAddress: prefillMacAddress,
        prefillHost: prefillHost,
        prefillDiscoveredIp: prefillDiscoveredIp,
        settings: settings,
        onSubmit: onSubmit,
        onError: onError,
      ),
    ),
  );
}

class _DeviceFormDialog extends StatefulWidget {
  const _DeviceFormDialog({
    this.initialDevice,
    this.prefillMacAddress,
    this.prefillHost,
    this.prefillDiscoveredIp,
    required this.settings,
    required this.onSubmit,
    required this.onError,
  });

  final Device? initialDevice;
  final String? prefillMacAddress;
  final String? prefillHost;
  final String? prefillDiscoveredIp;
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

  bool _showAdvanced = false;
  bool _isLoading = false;
  late bool _internalNetwork;

  String? _nameError;
  String? _macError;
  String? _hostError;
  String? _portError;
  String? _countError;
  String? _internalPortError;

  bool get _isEditing => widget.initialDevice != null;

  @override
  void initState() {
    super.initState();
    final d = widget.initialDevice;
    _internalNetwork = d?.internalNetwork ?? false;
    final discoveredIp = widget.prefillDiscoveredIp?.trim();
    final initialHost =
        d?.host ?? (widget.prefillHost ?? discoveredIp ?? 'itshuaan.ddns.net');

    _nameController = TextEditingController(text: d?.name ?? '');
    _macController = TextEditingController(
      text: formatMacAddress(d?.macAddress ?? widget.prefillMacAddress ?? ''),
    );
    _hostController = TextEditingController(text: initialHost);
    _portController = TextEditingController(
      text: (d?.port ?? widget.settings.defaultPort).toString(),
    );
    _internalPortController = TextEditingController(
      text: d?.internalPort?.toString() ?? '',
    );
    _countController = TextEditingController(
      text: (d?.packetCount ?? widget.settings.defaultPacketCount).toString(),
    );

    // Expand advanced automatically if editing a device with non-default options.
    if (d != null && (d.packetCount > 1 || d.internalPort != null)) {
      _showAdvanced = true;
    }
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

  Future<void> _pasteMacFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = data?.text?.trim() ?? '';
    if (raw.isEmpty) {
      widget.onError('Clipboard is empty');
      return;
    }
    final formatted = formatMacAddress(raw);
    if (formatted.isEmpty) {
      widget.onError('No MAC address hex characters found in clipboard');
      return;
    }
    setState(() {
      _macController.text = formatted;
      _macError = validateMac(formatted)
          ? null
          : 'Enter 12 hex characters (XX:XX:XX:XX:XX:XX)';
    });
  }

  Future<void> _handleSubmit() async {
    final name = _nameController.text.trim();
    final mac = _macController.text.trim();
    final rawHost = _hostController.text.trim();
    final host = rawHost.isEmpty
        ? 'itshuaan.ddns.net'
        : normalizeHostInput(rawHost);

    final rawPort = _portController.text.trim();
    final port = rawPort.isEmpty
        ? widget.settings.defaultPort
        : int.tryParse(rawPort);

    final rawInternalPort = _internalPortController.text.trim();
    final internalPort = rawInternalPort.isEmpty
        ? null
        : int.tryParse(rawInternalPort);

    final rawCount = _countController.text.trim();
    final count = rawCount.isEmpty ? 1 : int.tryParse(rawCount);

    final nameErr = name.isEmpty ? 'Enter a name for this device' : null;
    final macErr = !validateMac(mac)
        ? 'Enter a valid 12-character MAC (e.g. AA:BB:CC:DD:EE:FF)'
        : null;
    final hostErr = !validateHost(host)
        ? 'Enter a valid IP address or hostname'
        : null;
    final portErr = !validatePort(port) ? 'Port must be 1–65535' : null;
    final countErr = !validatePacketCount(count)
        ? 'Packet count must be 1–100'
        : null;
    final internalPortErr =
        (rawInternalPort.isNotEmpty && !validatePort(internalPort))
        ? 'Port must be 1–65535'
        : null;

    setState(() {
      _nameError = nameErr;
      _macError = macErr;
      _hostError = hostErr;
      _portError = portErr;
      _countError = countErr;
      _internalPortError = internalPortErr;
      if (countErr != null || internalPortErr != null) {
        _showAdvanced = true;
      }
    });

    if (nameErr != null ||
        macErr != null ||
        hostErr != null ||
        portErr != null ||
        countErr != null ||
        internalPortErr != null) {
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
          internalNetwork: _internalNetwork,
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
    final discoveredIp = widget.prefillDiscoveredIp?.trim();

    final advancedSummaryParts = <String>[
      if (_internalPortController.text.trim().isNotEmpty)
        'LAN ${_internalPortController.text.trim()}',
      if (_countController.text.trim() != '1' &&
          _countController.text.trim().isNotEmpty)
        '${_countController.text.trim()}x packets',
    ];

    return WolModalShell(
      maxWidth: 720,
      fullPage: true,
      child: Column(
        mainAxisSize: MainAxisSize.max,
        children: [
          WolModalHeader(
            eyebrow: _isEditing ? 'EDIT DEVICE' : 'ADD DEVICE',
            title: _isEditing ? 'Edit Device' : 'New Device',
            backButton: true,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (discoveredIp != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.busbar500.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.busbar500.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.info_outline,
                            size: 16,
                            color: AppColors.busbar400,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Discovered device address: $discoveredIp. Choose the wake destination in the Host field; network mode selects the router profile.',
                              style: AppTypography.sans(
                                fontSize: 12,
                                color: AppColors.ash300,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  WolInput(
                    controller: _nameController,
                    label: 'Device Name',
                    placeholder: 'e.g. Office PC or Home NAS',
                    error: _nameError,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) {
                      if (_nameError != null) setState(() => _nameError = null);
                    },
                  ),
                  const SizedBox(height: 16),

                  WolInput(
                    controller: _macController,
                    label: 'MAC Address',
                    placeholder: '00:11:22:33:44:55',
                    helperText: 'Paste or type hex characters — colons are added automatically.',
                    monospace: true,
                    maxLength: 17,
                    error: _macError,
                    inputFormatters: [MacAddressInputFormatter()],
                    textInputAction: TextInputAction.next,
                    onChanged: (_) {
                      if (_macError != null) setState(() => _macError = null);
                    },
                    suffix: IconButton(
                      tooltip: 'Paste MAC address',
                      onPressed: _pasteMacFromClipboard,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 38,
                        minHeight: 38,
                      ),
                      icon: const Icon(
                        Icons.content_paste,
                        size: 16,
                        color: AppColors.ash400,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: WolInput(
                          controller: _hostController,
                          label: 'Device IP or Hostname',
                          placeholder: '192.168.1.50 or host.ddns.net',
                          monospace: true,
                          error: _hostError,
                          textInputAction: TextInputAction.next,
                          onChanged: (_) {
                            if (_hostError != null) {
                              setState(() => _hostError = null);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: WolInput(
                          controller: _portController,
                          label: 'UDP Port',
                          placeholder: widget.settings.defaultPort.toString(),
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
                    ],
                  ),
                  if (discoveredIp != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Discovered address: $discoveredIp',
                      style: AppTypography.sans(
                        fontSize: 11,
                        color: AppColors.ash500,
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),
                  Text('NETWORK SCOPE', style: AppTypography.eyebrow),
                  const SizedBox(height: 4),
                  Text(
                    'Choose how you connect to this device. LAN and WAN use their matching router profiles.',
                    style: AppTypography.sans(
                      fontSize: 12,
                      color: AppColors.ash400,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _ScopeChoice(
                          label: 'LAN · Local network',
                          selected: _internalNetwork,
                          onTap: _isLoading
                              ? null
                              : () => setState(() => _internalNetwork = true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ScopeChoice(
                          label: 'WAN · Internet',
                          selected: !_internalNetwork,
                          onTap: _isLoading
                              ? null
                              : () => setState(() => _internalNetwork = false),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Collapsible Advanced Options
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setState(() => _showAdvanced = !_showAdvanced),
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
                            _showAdvanced
                                ? Icons.keyboard_arrow_up
                                : Icons.keyboard_arrow_down,
                            size: 18,
                            color: AppColors.ash400,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'ADVANCED OPTIONS',
                              style: AppTypography.eyebrow,
                            ),
                          ),
                          if (!_showAdvanced && advancedSummaryParts.isNotEmpty)
                            Text(
                              advancedSummaryParts.join(' · '),
                              style: AppTypography.mono(
                                fontSize: 11,
                                color: AppColors.busbar400,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  if (_showAdvanced) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.graphite950.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.graphite800),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: WolInput(
                                  controller: _countController,
                                  label: 'Packet Count',
                                  placeholder: '1',
                                  helperText: 'Send 2–5 if Wi-Fi drops packets',
                                  monospace: true,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  error: _countError,
                                  onChanged: (_) {
                                    setState(() => _countError = null);
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: WolInput(
                                  controller: _internalPortController,
                                  label: 'Forwarded LAN Port',
                                  placeholder: 'Optional (e.g. 9)',
                                  helperText: 'Reference note only',
                                  monospace: true,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  error: _internalPortError,
                                  onChanged: (_) {
                                    setState(() => _internalPortError = null);
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          WolModalFooter(
            transparent: true,
            children: [
              WolButton(
                variant: WolButtonVariant.ghost,
                onPressed: _isLoading
                    ? null
                    : () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              WolButton(
                isLoading: _isLoading,
                onPressed: _handleSubmit,
                child: Text(_isEditing ? 'Save' : 'Add'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ScopeChoice extends StatelessWidget {
  const _ScopeChoice({required this.label, required this.selected, this.onTap});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(8),
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected
            ? AppColors.busbar500.withValues(alpha: 0.14)
            : AppColors.graphite900,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: selected ? AppColors.busbar500 : AppColors.graphite800,
        ),
      ),
      child: Text(
        label,
        style: AppTypography.sans(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: selected ? AppColors.busbar400 : AppColors.ash400,
        ),
      ),
    ),
  );
}
