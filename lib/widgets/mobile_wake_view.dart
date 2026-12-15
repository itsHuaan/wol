import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/device.dart';
import '../theme/app_theme.dart';

enum _WakeStatus { standby, transmitting, sent }

/// Focused mobile wake screen based on the docs client's radial transmitter.
class MobileWakeView extends StatefulWidget {
  const MobileWakeView({
    super.key,
    required this.devices,
    required this.onWake,
    required this.onEdit,
    required this.onDelete,
  });

  final List<Device> devices;
  final Future<bool> Function(Device device) onWake;
  final ValueChanged<Device> onEdit;
  final ValueChanged<Device> onDelete;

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

  Widget _deviceDropdownEntry(Device item, {required bool selected}) {
    final host = item.host.trim().isEmpty
        ? '255.255.255.255'
        : item.host.trim();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          SizedBox(
            width: 17,
            child: Center(
              child: selected
                  ? Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppColors.busbar400,
                        shape: BoxShape.circle,
                      ),
                    )
                  : const Icon(
                      Icons.computer_outlined,
                      size: 17,
                      color: AppColors.ash400,
                    ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.frost,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$host · UDP ${item.port}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.mono(
                    fontSize: 10,
                    color: AppColors.ash400,
                  ),
                ),
                Text(
                  item.macAddress,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.mono(
                    fontSize: 9,
                    color: AppColors.ash500,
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
    final device = _selectedDevice;
    if (device == null) {
      return SizedBox(
        height: 300,
        child: Center(
          child: Text(
            'No devices available to wake',
            style: AppTypography.mono(fontSize: 13, color: AppColors.ash500),
          ),
        ),
      );
    }

    final isTransmitting = _status == _WakeStatus.transmitting;
    final isSent = _status == _WakeStatus.sent;
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : MediaQuery.sizeOf(context).height;
        final isShortWindow = availableHeight < 400;
        final wakeButtonSize = isShortWindow
            ? 64.0
            : (availableHeight * 0.22).clamp(132.0, 176.0);
        final dropdownWidth = constraints.maxWidth > 360
            ? 360.0
            : constraints.maxWidth;
        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('TARGET DEVICE', style: AppTypography.eyebrow),
                ),
                IconButton(
                  tooltip: 'Edit device',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => widget.onEdit(device),
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: 17,
                    color: AppColors.ash400,
                  ),
                ),
                IconButton(
                  tooltip: 'Delete device',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => widget.onDelete(device),
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: AppColors.ash400,
                  ),
                ),
              ],
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.graphite900.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.graphite700),
              ),
              child: PopupMenuButton<String>(
                enabled: !isTransmitting,
                position: PopupMenuPosition.under,
                offset: const Offset(0, 8),
                constraints: BoxConstraints(
                  minWidth: dropdownWidth,
                  maxWidth: dropdownWidth,
                  maxHeight: MediaQuery.sizeOf(context).height * 0.6,
                ),
                color: AppColors.graphite850,
                elevation: 12,
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: const BorderSide(color: AppColors.graphite700),
                ),
                onSelected: (id) {
                  setState(() {
                    _selectedDeviceId = id;
                    _status = _WakeStatus.standby;
                    _resetTimer?.cancel();
                  });
                },
                itemBuilder: (context) => [
                  for (final item in widget.devices)
                    PopupMenuItem<String>(
                      value: item.id,
                      height: 68,
                      child: _deviceDropdownEntry(
                        item,
                        selected: item.id == device.id,
                      ),
                    ),
                ],
                child: Row(
                  children: [
                    Expanded(
                      child: _deviceDropdownEntry(device, selected: true),
                    ),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppColors.ash500,
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: SizedBox(
                  width: wakeButtonSize + (isShortWindow ? 24 : 56),
                  height: wakeButtonSize + (isShortWindow ? 24 : 56),
                  child: AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, _) {
                      final pulse = isTransmitting
                          ? _pulseController.value
                          : 0.0;
                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          if (isTransmitting)
                            for (var ring = 0; ring < 2; ring++)
                              Container(
                                width:
                                    wakeButtonSize +
                                    8 +
                                    (ring * 20) +
                                    (pulse * 16),
                                height:
                                    wakeButtonSize +
                                    8 +
                                    (ring * 20) +
                                    (pulse * 16),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.phosphor.withValues(
                                      alpha:
                                          (0.22 - (ring * 0.07)) * (1 - pulse),
                                    ),
                                    width: 2,
                                  ),
                                ),
                              ),
                          GestureDetector(
                            onTap: isTransmitting || isSent
                                ? null
                                : _wakeSelectedDevice,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              width: wakeButtonSize,
                              height: wakeButtonSize,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    AppColors.graphite800,
                                    AppColors.graphite900,
                                  ],
                                ),
                                border: Border.all(
                                  color: isTransmitting || isSent
                                      ? AppColors.phosphor
                                      : AppColors.graphite700,
                                  width: 4,
                                ),
                                boxShadow: isTransmitting || isSent
                                    ? [
                                        BoxShadow(
                                          color: AppColors.phosphor.withValues(
                                            alpha: 0.25,
                                          ),
                                          blurRadius: 36,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Container(
                                margin: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      AppColors.graphite850,
                                      AppColors.graphite950,
                                    ],
                                  ),
                                  border: Border.all(
                                    color: AppColors.graphite700.withValues(
                                      alpha: 0.5,
                                    ),
                                  ),
                                ),
                                child: Icon(
                                  Icons.power_settings_new,
                                  size: wakeButtonSize * 0.36,
                                  color: isTransmitting || isSent
                                      ? AppColors.phosphor
                                      : AppColors.ash500,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: (isSent ? AppColors.phosphor : AppColors.graphite800)
                    .withValues(alpha: isSent ? 0.1 : 0.55),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: isSent
                      ? AppColors.phosphor.withValues(alpha: 0.5)
                      : AppColors.graphite700,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: isTransmitting
                          ? AppColors.busbar500
                          : isSent
                          ? AppColors.phosphor
                          : AppColors.graphite600,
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
                      fontSize: 11,
                      color: isSent
                          ? AppColors.phosphor
                          : isTransmitting
                          ? AppColors.busbar400
                          : AppColors.ash400,
                      letterSpacing: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
