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
    this.initialSelectedDeviceId,
    required this.onWake,
    this.onSelectedDeviceChanged,
    required this.onEdit,
    required this.onDelete,
    this.onCopyMac,
  });

  final List<Device> devices;
  final String? initialSelectedDeviceId;
  final Future<bool> Function(Device device) onWake;
  final ValueChanged<String>? onSelectedDeviceChanged;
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
    _selectedDeviceId = widget.initialSelectedDeviceId;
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

  Future<void> _openDevicePicker(Device current) async {
    final selectedId = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final colors = sheetContext.oneUi;
        final maxSheetHeight = MediaQuery.sizeOf(sheetContext).height * 0.68;

        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxSheetHeight),
            child: Container(
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(OneUiRadius.dialog),
                ),
                border: colors.isDark
                    ? Border(top: BorderSide(color: colors.border))
                    : null,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 10),
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.textTertiary.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(OneUiRadius.pill),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 14, 16, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Target device',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          icon: Icon(
                            Icons.close_rounded,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: colors.divider),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < widget.devices.length; i++) ...[
                            if (i > 0)
                              Divider(
                                height: 1,
                                thickness: 1,
                                indent: 58,
                                endIndent: 12,
                                color: colors.divider,
                              ),
                            _SheetDeviceOption(
                              device: widget.devices[i],
                              selected: widget.devices[i].id == current.id,
                              onTap: () =>
                                  Navigator.of(sheetContext)
                                      .pop(widget.devices[i].id),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (!mounted || selectedId == null || selectedId == _selectedDevice?.id) {
      return;
    }

    setState(() {
      _selectedDeviceId = selectedId;
      _status = _WakeStatus.standby;
      _resetTimer?.cancel();
    });
    widget.onSelectedDeviceChanged?.call(selectedId);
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
    final host = device.host.trim().isEmpty
        ? '255.255.255.255'
        : device.host.trim();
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
        final wakeButtonSize = (availableHeight * 0.25).clamp(64.0, 174.0);
        final accent = isTransmitting || isSent
            ? colors.success
            : colors.primary;

        final targetCard = OneUiCard(
          padding: EdgeInsets.fromLTRB(
            16,
            isShortWindow ? 8 : 12,
            8,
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
                  PopupMenuButton<String>(
                    tooltip: 'Device options',
                    padding: EdgeInsets.zero,
                    borderRadius: BorderRadius.circular(14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 168,
                      maxWidth: 220,
                    ),
                    onSelected: (value) {
                      if (value == 'edit') {
                        widget.onEdit(device);
                      } else if (value == 'copy') {
                        _copySelectedMac(device);
                      } else if (value == 'delete') {
                        widget.onDelete(device);
                      }
                    },
                    itemBuilder: (context) => [
                      OneUiPopupMenuItem<String>(
                        value: 'edit',
                        height: 44,
                        child: Row(
                          children: [
                            Icon(
                              Icons.edit_outlined,
                              size: 18,
                              color: colors.textSecondary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Edit device',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      OneUiPopupMenuItem<String>(
                        value: 'copy',
                        height: 44,
                        child: Row(
                          children: [
                            Icon(
                              Icons.copy_rounded,
                              size: 18,
                              color: colors.textSecondary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Copy MAC',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      OneUiPopupMenuItem<String>(
                        value: 'delete',
                        height: 44,
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: colors.danger,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Delete',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: colors.danger,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Center(
                        child: Icon(
                          Icons.more_vert_rounded,
                          size: 20,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Material(
                  color: colors.surfaceVariant.withValues(
                    alpha: colors.isDark ? 0.72 : 0.78,
                  ),
                  borderRadius: BorderRadius.circular(OneUiRadius.input),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: isTransmitting
                        ? null
                        : () => _openDevicePicker(device),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: colors.primarySoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.computer_rounded,
                              size: 19,
                              color: colors.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  device.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w600,
                                    color: colors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$host · UDP ${device.port}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.mono(
                                    fontSize: 11,
                                    color: colors.textSecondary,
                                  ),
                                ),
                                Text(
                                  device.macAddress,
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
                          const SizedBox(width: 8),
                          OneUiBadge(
                            label: device.internalNetwork ? 'LAN' : 'WAN',
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.unfold_more_rounded,
                            size: 20,
                            color: colors.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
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

class _SheetDeviceOption extends StatelessWidget {
  const _SheetDeviceOption({
    required this.device,
    required this.selected,
    required this.onTap,
  });

  final Device device;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.oneUi;
    final host = device.host.trim().isEmpty
        ? '255.255.255.255'
        : device.host.trim();

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: selected ? colors.primarySoft : colors.surfaceVariant,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.computer_rounded,
                size: 19,
                color: selected ? colors.primary : colors.textSecondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    device.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: selected ? colors.primary : colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$host · UDP ${device.port}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.mono(
                      fontSize: 11,
                      color: colors.textSecondary,
                    ),
                  ),
                  Text(
                    device.macAddress,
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
            const SizedBox(width: 8),
            OneUiBadge(label: device.internalNetwork ? 'LAN' : 'WAN'),
            const SizedBox(width: 8),
            if (selected)
              Icon(Icons.check_circle_rounded, size: 21, color: colors.primary)
            else
              Icon(
                Icons.radio_button_unchecked_rounded,
                size: 21,
                color: colors.textTertiary,
              ),
          ],
        ),
      ),
    );
  }
}
