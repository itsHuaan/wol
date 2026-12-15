import 'package:material_ui/material_ui.dart';

import '../models/app_settings.dart';
import '../models/device.dart';
import '../screens/device_form_page.dart';

export '../screens/device_form_page.dart'
    show DeviceFormData, DeviceFormPage, openDeviceFormPage;

/// Compatibility wrapper forwarding to the dedicated [DeviceFormPage].
Future<void> showDeviceFormModal({
  required BuildContext context,
  Device? initialDevice,
  String? prefillMacAddress,
  String? prefillHost,
  String? prefillDiscoveredIp,
  required AppSettings settings,
  required Future<void> Function(DeviceFormData data) onSubmit,
  required ValueChanged<String> onError,
}) {
  return openDeviceFormPage(
    context: context,
    initialDevice: initialDevice,
    prefillMacAddress: prefillMacAddress,
    prefillHost: prefillHost,
    prefillDiscoveredIp: prefillDiscoveredIp,
    settings: settings,
    onSubmit: onSubmit,
    onError: onError,
  );
}
