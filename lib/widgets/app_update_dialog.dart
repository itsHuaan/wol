import 'package:material_ui/material_ui.dart';

import '../services/app_update_service.dart';
import '../theme/app_theme.dart';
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
  String? _downloadedApkPath;
  String? _error;
  String? _status;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  bool _isWorking = false;

  double? get _progress => _totalBytes > 0
      ? (_receivedBytes / _totalBytes).clamp(0.0, 1.0).toDouble()
      : null;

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
            _status = 'Allow installs from WOL in Android settings, then tap Install update again.';
          });
        }
        return;
      }

      _downloadedApkPath ??= await widget.updateService.downloadApk(
        widget.release,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _receivedBytes = received;
            _totalBytes = total;
          });
        },
      );

      final installerOpened = await widget.updateService.installApk(
        _downloadedApkPath!,
      );
      if (!installerOpened) {
        await widget.updateService.openInstallPermissionSettings();
        if (mounted) {
          setState(() {
            _status = 'Allow installs from WOL in Android settings, then tap Install update again.';
          });
        }
        return;
      }

      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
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
    final releaseNotes = widget.release.releaseNotes.isEmpty
        ? 'No release notes were provided.'
        : widget.release.releaseNotes;

    return WolModalShell(
      maxWidth: 460,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const WolModalHeader(
            eyebrow: 'UPDATE AVAILABLE',
            title: 'New WOL version',
            leadingIcon: Icons.system_update_alt,
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Version ${widget.release.version}',
                    style: AppTypography.sans(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.frost,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${widget.release.fileName} · ${_formatBytes(widget.release.fileSize)}',
                    style: AppTypography.mono(
                      fontSize: 11,
                      color: AppColors.ash500,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('RELEASE NOTES', style: AppTypography.eyebrow),
                  const SizedBox(height: 8),
                  SelectableText(
                    releaseNotes,
                    style: AppTypography.sans(
                      fontSize: 13,
                      color: AppColors.ash300,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Android may ask you to allow WOL to install apps from this source before it opens the installer.',
                    style: AppTypography.sans(
                      fontSize: 11,
                      color: AppColors.ash500,
                      height: 1.4,
                    ),
                  ),
                  if (_isWorking && _downloadedApkPath == null) ...[
                    const SizedBox(height: 16),
                    LinearProgressIndicator(
                      value: _progress,
                      minHeight: 4,
                      backgroundColor: AppColors.graphite800,
                      color: AppColors.busbar500,
                    ),
                    if (_totalBytes > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        '${_formatBytes(_receivedBytes)} / ${_formatBytes(_totalBytes)}',
                        style: AppTypography.mono(
                          fontSize: 10,
                          color: AppColors.ash500,
                        ),
                      ),
                    ],
                  ],
                  if (_status != null || _error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error ?? _status!,
                      style: AppTypography.sans(
                        fontSize: 12,
                        color: _error == null
                            ? AppColors.busbar400
                            : AppColors.alarm400,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          WolModalFooter(
            children: [
              WolButton(
                variant: WolButtonVariant.ghost,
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
    );
  }
}
