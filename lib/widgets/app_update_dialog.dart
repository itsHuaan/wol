import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../services/app_update_service.dart';
import '../theme/app_theme.dart';
import 'ui_components.dart';
import 'wol_button.dart';
import 'wol_modal.dart';

Future<void> showAppUpdateDialog({
  required BuildContext context,
  required AppUpdateService updateService,
  required AppUpdateRelease release,
}) {
  return showWolModal<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'App update available',
    builder: (_) =>
        _AppUpdateDialog(updateService: updateService, release: release),
  );
}

class _AppUpdateDialog extends StatefulWidget {
  const _AppUpdateDialog({required this.updateService, required this.release});

  final AppUpdateService updateService;
  final AppUpdateRelease release;

  @override
  State<_AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<_AppUpdateDialog> {
  late String? _downloadedApkPath = widget.release.cachedApkPath;
  String? _error;
  String? _status;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  bool _isWorking = false;

  double? get _progress => _totalBytes > 0
      ? (_receivedBytes / _totalBytes).clamp(0.0, 1.0).toDouble()
      : null;

  String _friendlyError(Object error) {
    if (error is SocketException ||
        error is HttpException ||
        error is TimeoutException) {
      return 'Could not download the update. Check your internet connection and try again.';
    }
    if (error is FileSystemException) {
      return 'Could not save or verify the update. Check your connection and available storage, then try again.';
    }
    return 'Could not complete the update. Please try again.';
  }

  Future<void> _downloadAndInstall() async {
    if (_isWorking) return;
    setState(() {
      _isWorking = true;
      _error = null;
      _status = null;
    });

    try {
      if (!await widget.updateService.canInstallPackages()) {
        await widget.updateService.openInstallPermissionSettings();
        if (mounted) {
          setState(() {
            _status = 'Allow installs from WoL in Android settings, then tap Install update again.';
          });
        }
        return;
      }

      _downloadedApkPath = await widget.updateService.downloadApk(
        widget.release,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _receivedBytes = received;
            _totalBytes = total;
          });
        },
      );

      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;

      final installerOpened = await widget.updateService.installApk(
        _downloadedApkPath!,
        widget.release,
      );
      if (!installerOpened) {
        await widget.updateService.openInstallPermissionSettings();
        if (mounted) {
          setState(() {
            _status = 'Allow installs from WoL in Android settings, then tap Install update again.';
          });
        }
        return;
      }

      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.uiColors;
    final releaseNotes = widget.release.releaseNotes.isEmpty
        ? 'No release notes were provided.'
        : widget.release.releaseNotes;

    return PopScope<Object?>(
      canPop: !_isWorking,
      child: WolModalShell(
        maxWidth: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            WolModalHeader(
              eyebrow: 'UPDATE AVAILABLE',
              title: 'New WoL version',
              leadingIcon: Icons.system_update_alt_rounded,
              closeEnabled: !_isWorking,
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colors.surfaceVariant.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(UiRadius.control),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'Version ${widget.release.version}',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: colors.textPrimary,
                                ),
                              ),
                              const Spacer(),
                              UiBadge(
                                label: _formatBytes(widget.release.fileSize),
                                monospace: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.release.fileName,
                            style: AppTypography.mono(
                              fontSize: 12,
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Release notes',
                      style: AppTypography.sectionLabel(context),
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      releaseNotes,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: colors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Android may ask you to allow WoL to install apps from this source before it opens the installer.',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textTertiary,
                        height: 1.4,
                      ),
                    ),
                    if (_isWorking && _downloadedApkPath == null) ...[
                      const SizedBox(height: 16),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(UiRadius.pill),
                        child: LinearProgressIndicator(
                          value: _progress,
                          minHeight: 6,
                          backgroundColor: colors.surfaceVariant,
                          color: colors.primary,
                        ),
                      ),
                      if (_totalBytes > 0) ...[
                        const SizedBox(height: 6),
                        Text(
                          '${_formatBytes(_receivedBytes)} / ${_formatBytes(_totalBytes)}',
                          style: AppTypography.mono(
                            fontSize: 11,
                            color: colors.textTertiary,
                          ),
                        ),
                      ],
                    ],
                    if (_status != null || _error != null) ...[
                      const SizedBox(height: 14),
                      UiInfoBanner(
                        message: _error ?? _status!,
                        isError: _error != null,
                        icon: _error != null
                            ? Icons.error_outline_rounded
                            : Icons.info_outline_rounded,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            WolModalFooter(
              children: [
                WolButton(
                  variant: WolButtonVariant.secondary,
                  onPressed: _isWorking
                      ? null
                      : () => Navigator.of(context).pop(),
                  child: const Text('Later'),
                ),
                WolButton(
                  isLoading: _isWorking && _downloadedApkPath == null,
                  onPressed: _isWorking ? null : _downloadAndInstall,
                  child: Text(
                    _downloadedApkPath == null
                        ? 'Download & Install'
                        : 'Install Update',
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
