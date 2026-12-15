import 'package:material_ui/material_ui.dart';

import '../models/app_settings.dart';
import '../screens/settings_page.dart';

export '../screens/settings_page.dart' show SettingsPage, openSettingsPage;

/// Compatibility wrapper forwarding to the dedicated [SettingsPage].
Future<void> showSettingsModal({
  required BuildContext context,
  required AppSettings initialSettings,
  required Future<void> Function(AppSettings updated) onSave,
  required Future<void> Function() onCheckForUpdates,
  required bool showUpdateChecker,
}) {
  return openSettingsPage(
    context: context,
    initialSettings: initialSettings,
    onSave: onSave,
    onCheckForUpdates: onCheckForUpdates,
    showUpdateChecker: showUpdateChecker,
  );
}
