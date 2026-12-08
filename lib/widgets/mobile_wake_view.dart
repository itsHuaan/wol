import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/device.dart';
import '../theme/app_theme.dart';

enum _WakeUiStatus { idle, waking, success }

/// Replicates docs/wol-client/src/components/features/MobileWakeView.jsx.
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
    with TickerProviderStateMixin {
  int _selectedIndex = 0;
  _WakeUiStatus _wakeStatus = _WakeUiStatus.idle;
  bool _isDropdownOpen = false;
  bool _isPressed = false;
  Timer? _statusTimer;

  late final AnimationController _ringsController;
  late final AnimationController _dotPulseController;
  final LayerLink _selectorLink = LayerLink();

  @override
  void initState() {
    super.initState();
    _ringsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
    _dotPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    _ringsController.dispose();
    _dotPulseController.dispose();
    super.dispose();
  }

  Future<void> _handleWake(Device selectedDevice) async {
    if (_wakeStatus == _WakeUiStatus.waking ||
        _wakeStatus == _WakeUiStatus.success) {
      return;
    }

    _statusTimer?.cancel();
    setState(() {
      _isDropdownOpen = false;
      _wakeStatus = _WakeUiStatus.waking;
    });
    _ringsController.repeat();
    _dotPulseController.repeat(reverse: true);

    final results = await Future.wait([
      widget.onWake(selectedDevice),
      Future<bool>.delayed(const Duration(milliseconds: 1500), () => true),
    ]);

    if (!mounted) return;
    _ringsController.stop();
    _ringsController.reset();
    _dotPulseController.stop();
    _dotPulseController.reset();

    final succeeded = results[0];
    if (succeeded) {
      setState(() => _wakeStatus = _WakeUiStatus.success);
      _statusTimer = Timer(const Duration(milliseconds: 3000), () {
        if (mounted) {
          setState(() => _wakeStatus = _WakeUiStatus.idle);
        }
      });
    } else {
      setState(() => _wakeStatus = _WakeUiStatus.idle);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.devices.isEmpty) {
      return SizedBox(
        height: 256,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.dns_outlined,
              size: 48,
              color: AppColors.ash500.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'No devices available to wake',
              style: AppTypography.mono(fontSize: 14, color: AppColors.ash500),
            ),
          ],
        ),
      );
    }

    final safeIndex = math.min(_selectedIndex, widget.devices.length - 1);
    final selectedDevice = widget.devices[safeIndex];
    final isWaking = _wakeStatus == _WakeUiStatus.waking;
    final isActive = isWaking || _wakeStatus == _WakeUiStatus.success;
    final hostText = selectedDevice.host.trim().isNotEmpty
        ? selectedDevice.host
        : '255.255.255.255';

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Device Selector
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 384),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'TARGET DEVICE',
                              style: AppTypography.eyebrow,
                            ),
                            Row(
                              children: [
                                IconButton(
                                  onPressed: () => widget.onEdit(selectedDevice),
                                  tooltip: 'Edit device',
                                  constraints: const BoxConstraints(
                                    minWidth: 28,
                                    minHeight: 28,
                                  ),
                                  padding: const EdgeInsets.all(4),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 14,
                                    color: AppColors.ash400,
                                  ),
                                ),
                                IconButton(
                                  onPressed: () =>
                                      widget.onDelete(selectedDevice),
                                  tooltip: 'Delete device',
                                  constraints: const BoxConstraints(
                                    minWidth: 28,
                                    minHeight: 28,
                                  ),
                                  padding: const EdgeInsets.all(4),
                                  icon: Icon(
                                    Icons.delete_outline,
                                    size: 14,
                                    color:
                                        AppColors.alarm400.withValues(alpha: 0.7),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      CompositedTransformTarget(
                        link: _selectorLink,
                        child: GestureDetector(
                          onTap: () => setState(
                            () => _isDropdownOpen = !_isDropdownOpen,
                          ),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.graphite900.withValues(alpha: 0.8),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _isDropdownOpen
                                    ? AppColors.busbar500.withValues(alpha: 0.6)
                                    : AppColors.graphite700
                                        .withValues(alpha: 0.6),
                              ),
                            ),
                            child: Row(
                              children: [
                                Transform.rotate(
                                  angle: 0.785398,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    width: 8,
                                    height: 8,
                                    color: isActive
                                        ? AppColors.phosphor
                                        : AppColors.busbar500,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        selectedDevice.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.sans(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.frost,
                                          height: 1.25,
                                        ),
                                      ),
                                      Text(
                                        '${selectedDevice.macAddress} · $hostText:${selectedDevice.port}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.mono(
                                          fontSize: 11,
                                          color: AppColors.ash500,
                                          height: 1.25,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                AnimatedRotation(
                                  duration: const Duration(milliseconds: 300),
                                  turns: _isDropdownOpen ? 0.5 : 0.0,
                                  child: const Icon(
                                    Icons.keyboard_arrow_down,
                                    size: 16,
                                    color: AppColors.ash500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Radial Transmitter
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: SizedBox(
                  width: 240,
                  height: 240,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (isWaking) ...[
                        _PingRing(
                          controller: _ringsController,
                          delay: 0.0,
                          maxOpacity: 0.15,
                        ),
                        _PingRing(
                          controller: _ringsController,
                          delay: 0.25,
                          maxOpacity: 0.10,
                        ),
                        _PingRing(
                          controller: _ringsController,
                          delay: 0.50,
                          maxOpacity: 0.05,
                        ),
                      ],
                      Semantics(
                        button: true,
                        label: 'Wake ${selectedDevice.name}',
                        child: GestureDetector(
                          onTapDown: isActive
                              ? null
                              : (_) => setState(() => _isPressed = true),
                          onTapUp: (_) => setState(() => _isPressed = false),
                          onTapCancel: () =>
                              setState(() => _isPressed = false),
                          onTap: isActive
                              ? null
                              : () => _handleWake(selectedDevice),
                          child: AnimatedScale(
                            duration: const Duration(milliseconds: 120),
                            scale: _isPressed && !isActive ? 0.95 : 1.0,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 500),
                              width: 176,
                              height: 176,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isActive ? AppColors.graphite850 : null,
                                gradient: isActive
                                    ? null
                                    : const LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          AppColors.graphite800,
                                          AppColors.graphite900,
                                        ],
                                      ),
                                border: Border.all(
                                  width: 4,
                                  color: isActive
                                      ? AppColors.phosphor
                                      : AppColors.graphite700
                                          .withValues(alpha: 0.6),
                                ),
                                boxShadow: isActive
                                    ? [
                                        BoxShadow(
                                          color: AppColors.phosphor
                                              .withValues(alpha: 0.45),
                                          blurRadius: 50,
                                        ),
                                      ]
                                    : null,
                              ),
                              padding: const EdgeInsets.all(8),
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.graphite700
                                        .withValues(alpha: 0.4),
                                  ),
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      AppColors.graphite850,
                                      AppColors.graphite950,
                                    ],
                                  ),
                                ),
                                child: Center(
                                  child: Icon(
                                    Icons.power_settings_new,
                                    size: 64,
                                    color: isActive
                                        ? AppColors.phosphor
                                        : AppColors.ash500,
                                    shadows: isActive
                                        ? [
                                            Shadow(
                                              color: AppColors.phosphor
                                                  .withValues(alpha: 0.8),
                                              blurRadius: 12,
                                            ),
                                          ]
                                        : null,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Status Readout
              Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _wakeStatus == _WakeUiStatus.success
                        ? AppColors.phosphor.withValues(alpha: 0.1)
                        : AppColors.graphite900.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: _wakeStatus == _WakeUiStatus.success
                          ? AppColors.phosphor.withValues(alpha: 0.5)
                          : _wakeStatus == _WakeUiStatus.waking
                              ? AppColors.graphite700
                              : AppColors.graphite800,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedBuilder(
                        animation: _dotPulseController,
                        builder: (context, child) {
                          final opacity = _wakeStatus == _WakeUiStatus.waking
                              ? (0.4 + 0.6 * (1 - _dotPulseController.value))
                              : 1.0;
                          return Opacity(opacity: opacity, child: child);
                        },
                        child: Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _wakeStatus == _WakeUiStatus.waking
                                ? AppColors.busbar500
                                : _wakeStatus == _WakeUiStatus.success
                                    ? AppColors.phosphor
                                    : AppColors.graphite600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        switch (_wakeStatus) {
                          _WakeUiStatus.waking => 'TRANSMITTING',
                          _WakeUiStatus.success => 'PACKET SENT',
                          _WakeUiStatus.idle => 'STANDBY',
                        },
                        style: AppTypography.mono(
                          fontSize: 12,
                          letterSpacing: 1.68, // 0.14em
                          color: _wakeStatus == _WakeUiStatus.success
                              ? AppColors.phosphor
                              : _wakeStatus == _WakeUiStatus.waking
                                  ? AppColors.busbar400
                                  : AppColors.ash400,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Outside-click barrier + Dropdown menu overlay
        if (_isDropdownOpen) ...[
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => setState(() => _isDropdownOpen = false),
            ),
          ),
          CompositedTransformFollower(
            link: _selectorLink,
            showWhenUnlinked: false,
            targetAnchor: Alignment.bottomLeft,
            followerAnchor: Alignment.topLeft,
            offset: const Offset(0, 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 384, maxHeight: 240),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.graphite900.withValues(alpha: 0.96),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.graphite700.withValues(alpha: 0.6),
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0xAA000000),
                      blurRadius: 28,
                      offset: Offset(0, 12),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.all(6),
                    itemCount: widget.devices.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 2),
                    itemBuilder: (context, idx) {
                      final device = widget.devices[idx];
                      final selected = idx == safeIndex;
                      final dHost = device.host.trim().isNotEmpty
                          ? device.host
                          : '255.255.255.255';
                      return InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () {
                          setState(() {
                            _selectedIndex = idx;
                            _isDropdownOpen = false;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.busbar500.withValues(alpha: 0.1)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      device.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.sans(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: selected
                                            ? AppColors.busbar400
                                            : AppColors.frost,
                                      ),
                                    ),
                                    Text(
                                      '$dHost:${device.port}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.mono(
                                        fontSize: 10,
                                        color: AppColors.ash500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (selected)
                                const Padding(
                                  padding: EdgeInsets.only(left: 8),
                                  child: Icon(
                                    Icons.check_circle_outline,
                                    size: 14,
                                    color: AppColors.busbar500,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _PingRing extends StatelessWidget {
  const _PingRing({
    required this.controller,
    required this.delay,
    required this.maxOpacity,
  });

  final AnimationController controller;
  final double delay;
  final double maxOpacity;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final t = (controller.value - delay) % 1.0;
        final scale = 0.72 + (t * 0.48);
        final opacity = (1.0 - t) * maxOpacity;
        return Transform.scale(
          scale: scale,
          child: Container(
            width: 176,
            height: 176,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.phosphor.withValues(alpha: opacity),
            ),
          ),
        );
      },
    );
  }
}
