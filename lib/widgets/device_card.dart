import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/device.dart';
import '../theme/app_theme.dart';
import '../utils/network_validators.dart';
import '../utils/time_utils.dart';
import 'one_ui_components.dart';

enum _CardWakeStatus { idle, sending, sent }

/// Samsung One UI-inspired device control card for tablet and desktop grids.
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
    final colors = context.oneUi;
    final hostText = widget.device.host.trim().isNotEmpty
        ? widget.device.host.trim()
        : '255.255.255.255';
    final targetPort = widget.device.port;
    final targetLabel = '$hostText:$targetPort';
    final scopeLabel = widget.device.internalNetwork ? 'LAN' : 'WAN';
    final targetSummary = _describeTargetSummary(hostText, targetPort);

    final lastWakeText = widget.device.lastWokenAt != null
        ? formatFriendlyTimestamp(context, widget.device.lastWokenAt!)
        : 'Not sent yet';

    final isSending = _wakeStatus == _CardWakeStatus.sending;
    final isSent = _wakeStatus == _CardWakeStatus.sent;
    final hasExtraBadges =
        widget.device.packetCount > 1 ||
        (widget.device.internalPort != null &&
            widget.device.internalPort != widget.device.port);

    final cardBorderColor = isSent
        ? colors.success.withValues(alpha: 0.65)
        : _isCardHovered
        ? colors.primary.withValues(alpha: 0.45)
        : (colors.isDark ? colors.border : Colors.transparent);

    return MouseRegion(
      onEnter: (_) => setState(() => _isCardHovered = true),
      onExit: (_) => setState(() => _isCardHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(OneUiRadius.card),
          border: Border.all(color: cardBorderColor),
          boxShadow: _isCardHovered ? colors.floatingShadow : colors.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: isSent ? colors.successSoft : colors.primarySoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.computer_rounded,
                    size: 21,
                    color: isSent ? colors.success : colors.primary,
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
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          OneUiBadge(label: scopeLabel),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              targetSummary,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                PopupMenuButton<String>(
                  tooltip: 'Device options',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 168,
                    maxWidth: 220,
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
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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
                    PopupMenuItem<String>(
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
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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
                    PopupMenuItem<String>(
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
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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

            if (hasExtraBadges) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (widget.device.packetCount > 1)
                    OneUiBadge(
                      label: '${widget.device.packetCount}x packets',
                      color: colors.textSecondary,
                      backgroundColor: colors.surfaceVariant,
                      monospace: true,
                    ),
                  if (widget.device.internalPort != null &&
                      widget.device.internalPort != widget.device.port)
                    OneUiBadge(
                      label: 'LAN :${widget.device.internalPort}',
                      color: colors.textSecondary,
                      backgroundColor: colors.surfaceVariant,
                      monospace: true,
                    ),
                ],
              ),
            ],

            const SizedBox(height: 12),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: colors.surfaceVariant.withValues(
                  alpha: colors.isDark ? 0.65 : 0.72,
                ),
                borderRadius: BorderRadius.circular(OneUiRadius.input),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Tooltip(
                    message: 'Copy MAC address',
                    child: Semantics(
                      button: true,
                      label: 'Copy MAC address',
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        onEnter: (_) => setState(() => _isCopyHovered = true),
                        onExit: (_) => setState(() => _isCopyHovered = false),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: _handleCopyMac,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 74,
                                  child: Text(
                                    'MAC',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                      color: colors.textTertiary,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    widget.device.macAddress,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.mono(
                                      fontSize: 12.5,
                                      color: _isCopyHovered || _recentlyCopied
                                          ? colors.textPrimary
                                          : colors.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  _recentlyCopied
                                      ? Icons.check_rounded
                                      : Icons.copy_rounded,
                                  size: 14,
                                  color: _recentlyCopied
                                      ? colors.success
                                      : _isCopyHovered
                                      ? colors.primary
                                      : colors.textTertiary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      SizedBox(
                        width: 74,
                        child: Text(
                          'Destination',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: colors.textTertiary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          targetLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.mono(
                            fontSize: 12.5,
                            color: isSent
                                ? colors.success
                                : colors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      SizedBox(
                        width: 74,
                        child: Text(
                          'Last wake',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: colors.textTertiary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          lastWakeText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: widget.device.lastWokenAt != null
                                ? colors.textSecondary
                                : colors.textTertiary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            Semantics(
              button: true,
              label: 'Wake ${widget.device.name}',
              child: MouseRegion(
                cursor: isSending
                    ? SystemMouseCursors.basic
                    : SystemMouseCursors.click,
                onEnter: (_) => setState(() => _isWakeHovered = true),
                onExit: (_) => setState(() => _isWakeHovered = false),
                child: SizedBox(
                  height: 46,
                  width: double.infinity,
                  child: Material(
                    color: isSent
                        ? colors.successSoft
                        : isSending
                        ? colors.primarySoft
                        : _isWakeHovered
                        ? colors.primary
                        : colors.primarySoft,
                    borderRadius: BorderRadius.circular(OneUiRadius.pill),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: isSending ? null : _handleWake,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (isSending)
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colors.primary,
                                ),
                              )
                            else
                              Icon(
                                isSent
                                    ? Icons.check_circle_outline_rounded
                                    : Icons.power_settings_new_rounded,
                                size: 18,
                                color: isSent
                                    ? colors.success
                                    : _isWakeHovered
                                    ? colors.onPrimary
                                    : colors.primary,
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
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: isSent
                                      ? colors.success
                                      : isSending
                                      ? colors.primary
                                      : _isWakeHovered
                                      ? colors.onPrimary
                                      : colors.primary,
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
            ),
          ],
        ),
      ),
    );
  }
}
