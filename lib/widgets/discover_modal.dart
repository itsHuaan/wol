import 'package:material_ui/material_ui.dart';

import '../models/device.dart';
import '../models/discovered_device.dart';
import '../screens/discover_page.dart';
import '../services/network_discovery_service.dart';

export '../screens/discover_page.dart' show DiscoverPage, openDiscoverPage;

/// Compatibility wrapper forwarding to the dedicated [DiscoverPage].
Future<void> showDiscoverModal({
  required BuildContext context,
  required Future<List<DiscoveredDevice>> Function() onScan,
  Future<List<LocalSubnetInfo>> Function()? onGetSubnets,
  List<Device> existingDevices = const [],
  required ValueChanged<DiscoveredDevice> onSelect,
}) {
  return openDiscoverPage(
    context: context,
    onScan: onScan,
    onGetSubnets: onGetSubnets,
    existingDevices: existingDevices,
    onSelect: onSelect,
  );
}
