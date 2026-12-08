class WolTransmissionResult {
  const WolTransmissionResult({
    required this.macAddress,
    required this.targetHost,
    required this.resolvedAddress,
    required this.port,
    required this.packetSizeBytes,
    required this.packetsAttempted,
    required this.packetsSent,
    required this.broadcastEnabled,
    required this.routerPortForwardApplied,
    required this.transmittedAt,
  });

  final String macAddress;
  final String targetHost;
  final String resolvedAddress;
  final int port;
  final int packetSizeBytes;
  final int packetsAttempted;
  final int packetsSent;
  final bool broadcastEnabled;
  final bool routerPortForwardApplied;
  final DateTime transmittedAt;

  /// Explicitly distinguishes local UDP socket transmission from confirmation
  /// that the remote computer actually powered on.
  String describeTransmission({String? deviceName}) {
    final targetLabel = deviceName ?? macAddress;
    final countLabel = packetsSent == 1 ? '1 packet' : '$packetsSent packets';
    final routerSuffix = routerPortForwardApplied
        ? ' after router port-forward sync'
        : '';
    return 'Sent $countLabel ($packetSizeBytes B) to $targetLabel via $resolvedAddress:$port$routerSuffix. '
        'UDP dispatch succeeded locally; target power state is not independently confirmed.';
  }
}
