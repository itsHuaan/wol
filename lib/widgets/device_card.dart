import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/device.dart';
import '../theme/app_theme.dart';
import '../utils/network_validators.dart';
import '../utils/time_utils.dart';

enum _CardWakeStatus { idle, sending, sent }

/// Responsive device control card used across both mobile and desktop layouts.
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
  final Future<bool> Function(Device device) onWake;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onCopyMac;

  @override
  State<DeviceCard> createState() => _DeviceCardState();
}

class _DeviceCardState extends State<DeviceCard> {
  _CardWakeStatus _wakeStatus = _CardWakeStatus.idle;
  bool _isCardHovered = false;
  bool _isWakeHovered = false;
  bool _isCopyHovered = false;
  bool _recentlyCopied = false;
  Timer? _wakeResetTimer;
  Timer? _copyResetTimer;

  @override
  void dispose() {
    _wakeResetTimer?.cancel();
    _copyResetTimer?.cancel();
    super.dispose();
  }

  Future<void> _handleWake() async {
    if (_wakeStatus == _CardWakeStatus.sending) return;
    _wakeResetTimer?.cancel();
    setState(() => _wakeStatus = _CardWakeStatus.sending);

    final succeeded = await widget.onWake(widget.device);
    if (!mounted) return;

    if (succeeded) {
      setState(() => _wakeStatus = _CardWakeStatus.sent);
      _wakeResetTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() => _wakeStatus = _CardWakeStatus.idle);
        }
      });
    } else {
      setState(() => _wakeStatus = _CardWakeStatus.idle);
    }
  }

  Future<void> _handleCopyMac() async {
    await Clipboard.setData(ClipboardData(text: widget.device.macAddress));
    widget.onCopyMac();
    if (!mounted) return;
    _copyResetTimer?.cancel();
    setState(() => _recentlyCopied = true);
    _copyResetTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) {
        setState(() => _recentlyCopied = false);
      }
    });
  }

  String _describeTargetSummary(String hostText, int port) {
    if (hostText == '255.255.255.255') {
      return 'LAN Broadcast · Port $port';
    }
    if (isBroadcastHost(hostText)) {
      return 'Subnet Broadcast · Port $port';
    }
    return 'Direct Target · Port $port';
  }

  @override
  Widget build(BuildContext context) {
    final hostText = widget.device.host.trim().isNotEmpty
        ? widget.device.host.trim()
        : '255.255.255.255';
    final targetPort = widget.device.port;
    final targetLabel = '$hostText:$targetPort';
    final targetSummary = '${widget.device.internalNetwork ? 'LAN' : 'WAN'} · ${_describeTargetSummary(hostText, targetPort)}';

    final lastWakeText = widget.device.lastWokenAt != null
        ? formatFriendlyTimestamp(context, widget.device.lastWokenAt!)
        : 'Not sent yet';

    final isSending = _wakeStatus == _CardWakeStatus.sending;
    final isSent = _wakeStatus == _CardWakeStatus.sent;
    final hasExtraBadges = widget.device.packetCount > 1 ||
        (widget.device.internalPort != null &&
            widget.device.internalPort != widget.device.port);

    return MouseRegion(
      onEnter: (_) => setState(() => _isCardHovered = true),
      onExit: (_) => setState(() => _isCardHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _isCardHovered
              ? AppColors.graphite900
              : AppColors.graphite900.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSent
                ? AppColors.phosphor.withValues(alpha: 0.45)
                : _isCardHovered
                    ? AppColors.graphite700
                    : AppColors.graphite800,
          ),
          boxShadow: _isCardHovered
              ? [
                  BoxShadow(
                    color: AppColors.graphite950.withValues(alpha: 0.55),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header row: device badge, name, target summary, accessible menu
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: isSent
                        ? AppColors.phosphor.withValues(alpha: 0.14)
                        : AppColors.graphite850,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: isSent
                          ? AppColors.phosphor.withValues(alpha: 0.45)
                          : AppColors.graphite700,
                    ),
                  ),
                  child: Icon(
                    Icons.computer_outlined,
                    size: 18,
                    color: isSent ? AppColors.phosphor : AppColors.busbar400,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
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
                      const SizedBox(height: 2),
                      Text(
                        targetSummary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.sans(
                          fontSize: 12,
                          color: AppColors.ash400,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                PopupMenuButton<String>(
                  tooltip: 'Device options',
                  color: AppColors.graphite850,
                  elevation: 8,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 160, maxWidth: 220),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: const BorderSide(color: AppColors.graphite700),
                  ),
                  onSelected: (value) {
                    if (value == 'edit') {
                      widget.onEdit();
                    } else if (value == 'copy') {
                      _handleCopyMac();
                    } else if (value == 'delete') {
                      widget.onDelete();
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem<String>(
                      value: 'edit',
                      height: 40,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.edit_outlined,
                            size: 16,
                            color: AppColors.ash300,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Edit device',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.sans(
                                fontSize: 14,
                                color: AppColors.frost,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'copy',
                      height: 40,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.copy,
                            size: 16,
                            color: AppColors.ash300,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Copy MAC',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.sans(
                                fontSize: 14,
                                color: AppColors.frost,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'delete',
                      height: 40,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.delete_outline,
                            size: 16,
                            color: AppColors.alarm400,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Delete',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.sans(
                                fontSize: 14,
                                color: AppColors.alarm400,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  child: const SizedBox(
                    width: 40,
                    height: 40,
                    child: Center(
                      child: Icon(
                        Icons.more_vert,
                        size: 18,
                        color: AppColors.ash400,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            if (hasExtraBadges) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (widget.device.packetCount > 1)
                    _InfoBadge(
                      label: '${widget.device.packetCount}x packets',
                      color: AppColors.ash300,
                    ),
                  if (widget.device.internalPort != null &&
                      widget.device.internalPort != widget.device.port)
                    _InfoBadge(
                      label: 'LAN :${widget.device.internalPort}',
                      color: AppColors.ash400,
                    ),
                ],
              ),
            ],

            const SizedBox(height: 12),

            // Details container
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.graphite950.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.graphite800),
              ),
              child: Column(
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
                        behavior: HitTestBehavior.opaque,
                        onTap: _handleCopyMac,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 66,
                                child: Text(
                                  'MAC',
                                  style: AppTypography.mono(
                                    fontSize: 11,
                                    color: AppColors.ash500,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  widget.device.macAddress,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.mono(
                                    fontSize: 12,
                                    color: _isCopyHovered || _recentlyCopied
                                        ? AppColors.frost
                                        : AppColors.ash300,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                _recentlyCopied ? Icons.check : Icons.copy,
                                size: 13,
                                color: _recentlyCopied
                                    ? AppColors.phosphor
                                    : _isCopyHovered
                                        ? AppColors.busbar400
                                        : AppColors.ash500,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      SizedBox(
                        width: 66,
                        child: Text(
                          'Destination',
                          style: AppTypography.mono(
                            fontSize: 11,
                            color: AppColors.ash500,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          targetLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.mono(
                            fontSize: 12,
                            color: isSent ? AppColors.phosphor : AppColors.ash300,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      SizedBox(
                        width: 66,
                        child: Text(
                          'Last wake',
                          style: AppTypography.mono(
                            fontSize: 11,
                            color: AppColors.ash500,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          lastWakeText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.sans(
                            fontSize: 12,
                            color: widget.device.lastWokenAt != null
                                ? AppColors.ash300
                                : AppColors.ash500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Primary Wake CTA
            Semantics(
              button: true,
              label: 'Wake ${widget.device.name}',
              child: MouseRegion(
                cursor:
                    isSending ? SystemMouseCursors.basic : SystemMouseCursors.click,
                onEnter: (_) => setState(() => _isWakeHovered = true),
                onExit: (_) => setState(() => _isWakeHovered = false),
                child: GestureDetector(
                  onTap: isSending ? null : _handleWake,
                  child: SizedBox(
                    height: 44,
                    width: double.infinity,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: isSent
                            ? AppColors.phosphor.withValues(alpha: 0.16)
                            : isSending
                                ? AppColors.busbar500.withValues(alpha: 0.14)
                                : _isWakeHovered
                                    ? AppColors.busbar500
                                    : AppColors.graphite850,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSent
                              ? AppColors.phosphor.withValues(alpha: 0.65)
                              : isSending || _isWakeHovered
                                  ? AppColors.busbar500
                                  : AppColors.busbar500.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (isSending)
                            const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.busbar400,
                              ),
                            )
                          else
                            Icon(
                              isSent ? Icons.check_circle_outline : Icons.power_settings_new,
                              size: 16,
                              color: isSent
                                  ? AppColors.phosphor
                                  : _isWakeHovered
                                      ? AppColors.graphite950
                                      : AppColors.busbar400,
                            ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              isSent
                                  ? 'Packet Sent'
                                  : isSending
                                      ? 'Sending...'
                                      : 'Wake Device',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.sans(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: isSent
                                    ? AppColors.phosphor
                                    : isSending
                                        ? AppColors.busbar400
                                        : _isWakeHovered
                                            ? AppColors.graphite950
                                            : AppColors.busbar400,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoBadge extends StatelessWidget {
  const _InfoBadge({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: AppTypography.mono(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
