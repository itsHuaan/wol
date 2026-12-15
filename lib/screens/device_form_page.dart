import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/app_settings.dart';
import '../models/device.dart';
import '../theme/app_theme.dart';
import '../utils/mac_utils.dart';
import '../utils/network_validators.dart';
import '../widgets/one_ui_components.dart';
import '../widgets/wol_button.dart';
import '../widgets/wol_input.dart';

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

/// Navigates to the dedicated Add/Edit Device page.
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
      builder: (_) => DeviceFormPage(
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

/// Dedicated Samsung One UI-inspired page for adding or editing a device.
class DeviceFormPage extends StatefulWidget {
  const DeviceFormPage({
    super.key,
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
  State<DeviceFormPage> createState() => _DeviceFormPageState();
}

class _DeviceFormPageState extends State<DeviceFormPage> {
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
    final colors = context.oneUi;
    final discoveredIp = widget.prefillDiscoveredIp?.trim();

    final advancedSummaryParts = <String>[
      if (_internalPortController.text.trim().isNotEmpty)
        'LAN ${_internalPortController.text.trim()}',
      if (_countController.text.trim() != '1' &&
          _countController.text.trim().isNotEmpty)
        '${_countController.text.trim()}x packets',
    ];

    return Scaffold(
      backgroundColor: colors.canvas,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;
          final isWide = width >= OneUiBreakpoints.tablet;
          final isCompact = height < OneUiBreakpoints.shortWindow;
          final horizontalPadding = isWide ? 28.0 : 16.0;

          return Column(
            children: [
              Expanded(
                child: SafeArea(
                  bottom: false,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      0,
                      horizontalPadding,
                      28,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: OneUiSpacing.formMaxWidth,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            OneUiPageHeader(
                              horizontalPadding: 4,
                              compact: isCompact,
                              showBackButton: true,
                              onBack: _isLoading
                                  ? null
                                  : () => Navigator.of(context).pop(),
                              eyebrow: _isEditing
                                  ? 'EDIT DEVICE'
                                  : 'ADD DEVICE',
                              title: _isEditing ? 'Edit Device' : 'New Device',
                              subtitle: _isEditing
                                  ? 'Update connection details and Wake-on-LAN options.'
                                  : 'Save a computer to wake it over LAN or WAN.',
                            ),
                            if (discoveredIp != null) ...[
                              OneUiInfoBanner(
                                message:
                                    'Discovered device address: $discoveredIp. Choose the wake destination in the Host field; network mode selects the router profile.',
                              ),
                              const SizedBox(height: 18),
                            ],
                            const OneUiSectionHeader(title: 'Device identity'),
                            OneUiCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  WolInput(
                                    controller: _nameController,
                                    label: 'Device Name',
                                    placeholder: 'e.g. Office PC or Home NAS',
                                    error: _nameError,
                                    textInputAction: TextInputAction.next,
                                    onChanged: (_) {
                                      if (_nameError != null) {
                                        setState(() => _nameError = null);
                                      }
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
                                    inputFormatters: [
                                      MacAddressInputFormatter(),
                                    ],
                                    textInputAction: TextInputAction.next,
                                    onChanged: (_) {
                                      if (_macError != null) {
                                        setState(() => _macError = null);
                                      }
                                    },
                                    suffix: IconButton(
                                      tooltip: 'Paste MAC address',
                                      onPressed: _pasteMacFromClipboard,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                        minWidth: 44,
                                        minHeight: 44,
                                      ),
                                      icon: Icon(
                                        Icons.content_paste_rounded,
                                        size: 18,
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                            const OneUiSectionHeader(
                              title: 'Destination & network',
                            ),
                            OneUiCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _ResponsiveFieldPair(
                                    firstFlex: 3,
                                    secondFlex: 1,
                                    first: WolInput(
                                      controller: _hostController,
                                      label: 'Device IP or Hostname',
                                      placeholder:
                                          '192.168.1.50 or host.ddns.net',
                                      monospace: true,
                                      error: _hostError,
                                      textInputAction: TextInputAction.next,
                                      onChanged: (_) {
                                        if (_hostError != null) {
                                          setState(() => _hostError = null);
                                        }
                                      },
                                    ),
                                    second: WolInput(
                                      controller: _portController,
                                      label: 'UDP Port',
                                      placeholder: widget.settings.defaultPort
                                          .toString(),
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
                                  if (discoveredIp != null) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      'Discovered address: $discoveredIp',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colors.textTertiary,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 18),
                                  Divider(
                                    height: 1,
                                    thickness: 1,
                                    color: colors.divider,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Network scope',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Choose how you connect to this device. LAN and WAN use their matching router profiles.',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: colors.textSecondary,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  OneUiSegmentedControl<bool>(
                                    enabled: !_isLoading,
                                    value: _internalNetwork,
                                    onChanged: (val) =>
                                        setState(() => _internalNetwork = val),
                                    options: const [
                                      OneUiSegmentOption(
                                        value: true,
                                        label: 'LAN · Local network',
                                      ),
                                      OneUiSegmentOption(
                                        value: false,
                                        label: 'WAN · Internet',
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                            OneUiCard(
                              padding: EdgeInsets.zero,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  InkWell(
                                    onTap: () => setState(
                                      () => _showAdvanced = !_showAdvanced,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                        vertical: 16,
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.tune_rounded,
                                            size: 20,
                                            color: colors.primary,
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  'Advanced options',
                                                  style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w600,
                                                    color: colors.textPrimary,
                                                  ),
                                                ),
                                                if (!_showAdvanced &&
                                                    advancedSummaryParts
                                                        .isNotEmpty) ...[
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    advancedSummaryParts.join(
                                                      ' · ',
                                                    ),
                                                    style: AppTypography.mono(
                                                      fontSize: 12,
                                                      color: colors.primary,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                          Icon(
                                            _showAdvanced
                                                ? Icons
                                                      .keyboard_arrow_up_rounded
                                                : Icons
                                                      .keyboard_arrow_down_rounded,
                                            size: 22,
                                            color: colors.textSecondary,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (_showAdvanced) ...[
                                    Divider(
                                      height: 1,
                                      thickness: 1,
                                      color: colors.divider,
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.all(20),
                                      child: _ResponsiveFieldPair(
                                        firstFlex: 1,
                                        secondFlex: 1,
                                        first: WolInput(
                                          controller: _countController,
                                          label: 'Packet Count',
                                          placeholder: '1',
                                          helperText:
                                              'Send 2–5 if Wi-Fi drops packets',
                                          monospace: true,
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                          ],
                                          error: _countError,
                                          onChanged: (_) {
                                            setState(() => _countError = null);
                                          },
                                        ),
                                        second: WolInput(
                                          controller: _internalPortController,
                                          label: 'Forwarded LAN Port',
                                          placeholder: 'Optional (e.g. 9)',
                                          helperText: 'Reference note only',
                                          monospace: true,
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                          ],
                                          error: _internalPortError,
                                          onChanged: (_) {
                                            setState(
                                              () => _internalPortError = null,
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                  ],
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
              OneUiBottomActionBar(
                children: [
                  WolButton(
                    variant: WolButtonVariant.secondary,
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
          );
        },
      ),
    );
  }
}

class _ResponsiveFieldPair extends StatelessWidget {
  const _ResponsiveFieldPair({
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
