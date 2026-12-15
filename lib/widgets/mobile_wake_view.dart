import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/device.dart';
import '../theme/app_theme.dart';
import '../utils/time_utils.dart';
import 'one_ui_components.dart';

enum _WakeStatus { standby, transmitting, sent }

/// One UI focused mobile wake view keeping target selection and the primary
/// power trigger comfortably in thumb reach.
class MobileWakeView extends StatefulWidget {
  const MobileWakeView({
    super.key,
    required this.devices,
    required this.onWake,
    required this.onEdit,
    required this.onDelete,
    this.onCopyMac,
  });

  final List<Device> devices;
  final Future<bool> Function(Device device) onWake;
  final ValueChanged<Device> onEdit;
  final ValueChanged<Device> onDelete;
  final VoidCallback? onCopyMac;

  @override
  State<MobileWakeView> createState() => _MobileWakeViewState();
}

class _MobileWakeViewState extends State<MobileWakeView>
    with SingleTickerProviderStateMixin {
  String? _selectedDeviceId;
  _WakeStatus _status = _WakeStatus.standby;
  Timer? _resetTimer;
  late final AnimationController _pulseController;

  Device? get _selectedDevice {
    if (widget.devices.isEmpty) return null;
    for (final device in widget.devices) {
      if (device.id == _selectedDeviceId) return device;
    }
    return widget.devices.first;
  }

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void didUpdateWidget(covariant MobileWakeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.devices.isEmpty) {
      _selectedDeviceId = null;
      _status = _WakeStatus.standby;
      _pulseController.stop();
    } else if (!widget.devices.any(
      (device) => device.id == _selectedDeviceId,
    )) {
      _selectedDeviceId = widget.devices.first.id;
      _status = _WakeStatus.standby;
      _resetTimer?.cancel();
      _pulseController.stop();
    }
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _wakeSelectedDevice() async {
    final device = _selectedDevice;
    if (device == null || _status == _WakeStatus.transmitting) return;

    _resetTimer?.cancel();
    setState(() => _status = _WakeStatus.transmitting);
    _pulseController.repeat(reverse: true);
    final succeeded = await widget.onWake(device);
    if (!mounted) return;
    _pulseController.stop();
    _pulseController.value = 0;
    if (!succeeded) {
      setState(() => _status = _WakeStatus.standby);
      return;
    }

    setState(() => _status = _WakeStatus.sent);
    _resetTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _status = _WakeStatus.standby);
    });
  }

  Future<void> _copySelectedMac(Device device) async {
    await Clipboard.setData(ClipboardData(text: device.macAddress));
    widget.onCopyMac?.call();
  }

  Widget _deviceDropdownEntry(
    BuildContext context,
    Device item, {
    required bool selected,
  }) {
    final colors = context.oneUi;
    final host = item.host.trim().isEmpty
        ? '255.255.255.255'
        : item.host.trim();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: selected ? colors.primarySoft : colors.surfaceVariant,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              Icons.computer_rounded,
              size: 18,
              color: selected ? colors.primary : colors.textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$host · UDP ${item.port}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.mono(
                    fontSize: 11,
                    color: colors.textSecondary,
                  ),
                ),
                Text(
                  item.macAddress,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.mono(
                    fontSize: 10.5,
                    color: colors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    final device = _selectedDevice;
    if (device == null) {
      return SizedBox(
        height: 280,
        child: Center(
          child: Text(
            'No devices available to wake',
            style: TextStyle(fontSize: 14, color: colors.textTertiary),
          ),
        ),
      );
    }

    final isTransmitting = _status == _WakeStatus.transmitting;
    final isSent = _status == _WakeStatus.sent;
    final lastWakeLabel = device.lastWokenAt != null
        ? formatFriendlyTimestamp(context, device.lastWokenAt!)
        : 'Not sent yet';

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : MediaQuery.sizeOf(context).height;
        final isShortWindow = availableHeight < 340;
        final needsScroll = availableHeight < 270;
        final wakeButtonSize = isShortWindow
            ? 64.0
            : (availableHeight * 0.24).clamp(124.0, 174.0);
        final dropdownWidth = constraints.maxWidth > 360
            ? 360.0
            : constraints.maxWidth;

        final accent = isTransmitting || isSent
            ? colors.success
            : colors.primary;

        final targetCard = OneUiCard(
          padding: EdgeInsets.fromLTRB(
            16,
            isShortWindow ? 8 : 14,
            10,
            isShortWindow ? 10 : 14,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'TARGET DEVICE',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                        color: colors.textTertiary,
                      ),
                    ),
                  ),
                  if (widget.onCopyMac != null)
                    IconButton(
                      tooltip: 'Copy MAC address',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _copySelectedMac(device),
                      icon: Icon(
                        Icons.copy_rounded,
                        size: 18,
                        color: colors.textSecondary,
                      ),
                    ),
                  IconButton(
                    tooltip: 'Edit device',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => widget.onEdit(device),
                    icon: Icon(
                      Icons.edit_outlined,
                      size: 19,
                      color: colors.textSecondary,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete device',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => widget.onDelete(device),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: colors.danger,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: colors.surfaceVariant.withValues(
                    alpha: colors.isDark ? 0.72 : 0.78,
                  ),
                  borderRadius: BorderRadius.circular(OneUiRadius.input),
                ),
                child: DropdownButton<String>(
                  value: device.id,
                  isExpanded: true,
                  itemHeight: null,
                  menuWidth: dropdownWidth,
                  menuMaxHeight: MediaQuery.sizeOf(context).height * 0.6,
                  borderRadius: BorderRadius.circular(20),
                  elevation: 10,
                  underline: const SizedBox.shrink(),
                  dropdownColor: colors.surfaceElevated,
                  iconEnabledColor: colors.textSecondary,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded),
                  alignment: AlignmentDirectional.centerStart,
                  style: TextStyle(fontSize: 14, color: colors.textPrimary),
                  selectedItemBuilder: (context) => [
                    for (final item in widget.devices)
                      _deviceDropdownEntry(
                        context,
                        item,
                        selected: item.id == device.id,
                      ),
                  ],
                  items: [
                    for (final item in widget.devices)
                      DropdownMenuItem<String>(
                        value: item.id,
                        child: _deviceDropdownEntry(
                          context,
                          item,
                          selected: item.id == device.id,
                        ),
                      ),
                  ],
                  onChanged: isTransmitting
                      ? null
                      : (id) {
                          if (id == null) return;
                          setState(() {
                            _selectedDeviceId = id;
                            _status = _WakeStatus.standby;
                            _resetTimer?.cancel();
                          });
                        },
                ),
              ),
              if (!isShortWindow) ...[
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OneUiBadge(label: device.internalNetwork ? 'LAN' : 'WAN'),
                      Text(
                        'Last wake: $lastWakeLabel',
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );

        final powerRing = SizedBox(
          width: wakeButtonSize + (isShortWindow ? 24 : 52),
          height: wakeButtonSize + (isShortWindow ? 24 : 52),
          child: AnimatedBuilder(
            animation: _pulseController,
            builder: (context, _) {
              final pulse = isTransmitting ? _pulseController.value : 0.0;
              return Stack(
                alignment: Alignment.center,
                children: [
                  if (isTransmitting)
                    for (var ring = 0; ring < 2; ring++)
                      Container(
                        width: wakeButtonSize + 8 + (ring * 18) + (pulse * 16),
                        height: wakeButtonSize + 8 + (ring * 18) + (pulse * 16),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: colors.success.withValues(
                              alpha: (0.32 - (ring * 0.1)) * (1 - pulse),
                            ),
                            width: 2.5,
                          ),
                        ),
                      ),
                  Semantics(
                    button: true,
                    label: 'Wake ${device.name}',
                    child: Material(
                      color: Colors.transparent,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: isTransmitting || isSent
                            ? null
                            : _wakeSelectedDevice,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 260),
                          width: wakeButtonSize,
                          height: wakeButtonSize,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: colors.surface,
                            border: Border.all(
                              color: isTransmitting || isSent
                                  ? colors.success
                                  : colors.primary.withValues(alpha: 0.45),
                              width: 4,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: accent.withValues(
                                  alpha: isTransmitting || isSent ? 0.28 : 0.12,
                                ),
                                blurRadius: isTransmitting || isSent ? 32 : 20,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Container(
                            margin: EdgeInsets.all(isShortWindow ? 6 : 10),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isTransmitting || isSent
                                  ? colors.successSoft
                                  : colors.primarySoft,
                            ),
                            child: Icon(
                              isSent
                                  ? Icons.check_rounded
                                  : Icons.power_settings_new,
                              size: wakeButtonSize * 0.36,
                              color: accent,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );

        final statusPill = Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: isSent
                ? colors.successSoft
                : isTransmitting
                ? colors.primarySoft
                : colors.surface,
            borderRadius: BorderRadius.circular(OneUiRadius.pill),
            border: colors.isDark
                ? Border.all(
                    color: isSent
                        ? colors.success.withValues(alpha: 0.45)
                        : colors.border,
                  )
                : null,
            boxShadow: colors.cardShadow,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: isTransmitting
                      ? colors.primary
                      : isSent
                      ? colors.success
                      : colors.textTertiary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                isTransmitting
                    ? 'TRANSMITTING'
                    : isSent
                    ? 'PACKET SENT'
                    : 'STANDBY',
                style: AppTypography.mono(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: isSent
                      ? colors.success
                      : isTransmitting
                      ? colors.primary
                      : colors.textSecondary,
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
        );

        if (needsScroll) {
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                targetCard,
                const SizedBox(height: 12),
                powerRing,
                const SizedBox(height: 10),
                statusPill,
              ],
            ),
          );
        }

        return Column(
          children: [
            targetCard,
            Expanded(child: Center(child: powerRing)),
            statusPill,
          ],
        );
      },
    );
  }
}
