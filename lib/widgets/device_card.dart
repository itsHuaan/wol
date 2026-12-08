import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/device.dart';
import '../models/wake_mode.dart';
import '../theme/app_theme.dart';

/// Replicates docs/wol-client/src/components/features/DeviceCard.jsx.
class DeviceCard extends StatefulWidget {
  const DeviceCard({
    super.key,
    required this.device,
    required this.onWake,
    required this.onEdit,
    required this.onDelete,
    required this.onCopyMac,
  });

  final Device device;
  final Future<void> Function(Device device) onWake;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onCopyMac;

  @override
  State<DeviceCard> createState() => _DeviceCardState();
}

class _DeviceCardState extends State<DeviceCard>
    with SingleTickerProviderStateMixin {
  bool _isWaking = false;
  bool _isCardHovered = false;
  bool _isWakeHovered = false;
  bool _isCopyHovered = false;
  Timer? _resetTimer;
  late final AnimationController _pulseController;
  late final Animation<double> _pulseOpacity;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _pulseOpacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 0.45)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.45, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
    ]).animate(_pulseController);
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _handleWake() async {
    if (_isWaking) return;
    setState(() => _isWaking = true);
    _pulseController.repeat();

    try {
      await widget.onWake(widget.device);
    } finally {
      _resetTimer?.cancel();
      _resetTimer = Timer(const Duration(milliseconds: 1500), () {
        if (mounted) {
          _pulseController.stop();
          _pulseController.reset();
          setState(() => _isWaking = false);
        }
      });
    }
  }

  Future<void> _handleCopyMac() async {
    await Clipboard.setData(ClipboardData(text: widget.device.macAddress));
    widget.onCopyMac();
  }

  @override
  Widget build(BuildContext context) {
    final syncTimestamp = widget.device.updatedAt ?? widget.device.createdAt;
    final syncText = syncTimestamp != null
        ? 'sync ${MaterialLocalizations.of(context).formatShortDate(syncTimestamp)}'
        : 'not synced';

    final hostText = widget.device.host.trim().isNotEmpty
        ? widget.device.host
        : '255.255.255.255';
    final targetLabel = '$hostText:${widget.device.port}';

    return MouseRegion(
      onEnter: (_) => setState(() => _isCardHovered = true),
      onExit: (_) => setState(() => _isCardHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: _isCardHovered
              ? AppColors.graphite900
              : AppColors.graphite900.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _isCardHovered
                ? AppColors.graphite700
                : AppColors.graphite800,
          ),
          boxShadow: _isCardHovered
              ? [
                  BoxShadow(
                    color: AppColors.graphite900.withValues(alpha: 0.4),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Header row
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          AnimatedBuilder(
                            animation: _pulseOpacity,
                            builder: (context, _) {
                              return Opacity(
                                opacity: _isWaking ? _pulseOpacity.value : 1.0,
                                child: Transform.rotate(
                                  angle: 0.785398, // 45 deg
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 300),
                                    width: 8,
                                    height: 8,
                                    color: _isWaking
                                        ? AppColors.phosphor
                                        : AppColors.busbar500,
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              widget.device.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.sans(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: AppColors.frost,
                                height: 1.25,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        syncText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.mono(
                          fontSize: 11,
                          color: AppColors.ash500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                PopupMenuButton<String>(
                  tooltip: 'Device options',
                  color: AppColors.graphite850,
                  elevation: 8,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 128, maxWidth: 140),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                    side: const BorderSide(color: AppColors.graphite700),
                  ),
                  onSelected: (value) {
                    if (value == 'edit') {
                      widget.onEdit();
                    } else if (value == 'delete') {
                      widget.onDelete();
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem<String>(
                      value: 'edit',
                      height: 36,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.edit_outlined,
                            size: 14,
                            color: AppColors.ash300,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Edit',
                            style: AppTypography.sans(
                              fontSize: 14,
                              color: AppColors.ash300,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'delete',
                      height: 36,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.delete_outline,
                            size: 14,
                            color: AppColors.alarm400,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Delete',
                            style: AppTypography.sans(
                              fontSize: 14,
                              color: AppColors.alarm400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      Icons.more_vert,
                      size: 16,
                      color: AppColors.ash500,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Bottom details + Wake button
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  button: true,
                  label: 'Copy MAC address',
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    onEnter: (_) => setState(() => _isCopyHovered = true),
                    onExit: (_) => setState(() => _isCopyHovered = false),
                    child: GestureDetector(
                      onTap: _handleCopyMac,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.copy,
                            size: 12,
                            color: _isCopyHovered
                                ? AppColors.busbar500
                                : AppColors.ash500,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              widget.device.macAddress,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.mono(
                                fontSize: 12,
                                color: _isCopyHovered
                                    ? AppColors.frost
                                    : AppColors.ash400,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    SizedBox(
                      width: 12,
                      child: Center(
                        child: Text(
                          '@',
                          style: AppTypography.mono(
                            fontSize: 12,
                            color: AppColors.ash500,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        targetLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.mono(
                          fontSize: 12,
                          color: _isWaking
                              ? AppColors.phosphor
                              : AppColors.ash400,
                        ),
                      ),
                    ),
                    if (widget.device.wakeMode == WakeMode.full ||
                        widget.device.packetCount > 1)
                      Text(
                        [
                          if (widget.device.wakeMode == WakeMode.full) 'FULL',
                          if (widget.device.packetCount > 1)
                            'x${widget.device.packetCount}',
                        ].join(' · '),
                        style: AppTypography.mono(
                          fontSize: 10,
                          color: AppColors.ash500,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Semantics(
                  button: true,
                  label: 'Wake ${widget.device.name}',
                  child: MouseRegion(
                    cursor: _isWaking
                        ? SystemMouseCursors.basic
                        : SystemMouseCursors.click,
                    onEnter: (_) => setState(() => _isWakeHovered = true),
                    onExit: (_) => setState(() => _isWakeHovered = false),
                    child: GestureDetector(
                      onTap: _isWaking ? null : _handleWake,
                      child: AnimatedBuilder(
                        animation: _pulseOpacity,
                        builder: (context, child) {
                          return Opacity(
                            opacity: _isWaking ? _pulseOpacity.value : 1.0,
                            child: child,
                          );
                        },
                        child: SizedBox(
                          height: 40,
                          width: double.infinity,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            decoration: BoxDecoration(
                              color: _isWaking
                                  ? AppColors.phosphor.withValues(alpha: 0.15)
                                  : _isWakeHovered
                                      ? AppColors.busbar500
                                      : AppColors.graphite850,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _isWaking
                                    ? AppColors.phosphor.withValues(alpha: 0.6)
                                    : _isWakeHovered
                                        ? AppColors.busbar500
                                        : AppColors.busbar500
                                            .withValues(alpha: 0.4),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.power_settings_new,
                                  size: 16,
                                  color: _isWaking
                                      ? AppColors.phosphor
                                      : _isWakeHovered
                                          ? AppColors.graphite950
                                          : AppColors.busbar500,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _isWaking ? 'SENT' : 'WAKE',
                                  style: AppTypography.mono(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.9,
                                    color: _isWaking
                                        ? AppColors.phosphor
                                        : _isWakeHovered
                                            ? AppColors.graphite950
                                            : AppColors.busbar500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
