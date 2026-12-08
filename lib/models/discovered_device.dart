class DiscoveredDevice {
  const DiscoveredDevice({
    required this.ipAddress,
    required this.interfaceName,
    this.macAddress,
    this.isReachable = true,
  });

  final String ipAddress;
  final String? macAddress;
  final String interfaceName;
  final bool isReachable;

  bool get hasMacAddress =>
      macAddress != null && macAddress!.trim().isNotEmpty;
}
