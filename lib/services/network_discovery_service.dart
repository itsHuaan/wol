import 'dart:async';
import 'dart:io';

import '../models/discovered_device.dart';

typedef InterfaceLister = Future<List<NetworkInterface>> Function({
  bool includeLoopback,
  bool includeLinkLocal,
  InternetAddressType type,
});

/// Discovers LAN devices natively using `dart:io` interfaces, safe `/proc/net/arp`
/// inspection where permitted by the OS, and bounded subnet probing.
/// Replaces the backend `/api/v1/network/devices/arp-table` and `refresh-arp` APIs.
class NetworkDiscoveryService {
  NetworkDiscoveryService({
    InterfaceLister? listInterfaces,
    this.arpTablePath = '/proc/net/arp',
  }) : _listInterfaces = listInterfaces ?? NetworkInterface.list;

  final InterfaceLister _listInterfaces;
  final String arpTablePath;

  static const List<int> _probePorts = [80, 443, 22, 445, 3389, 8080];

  /// Scans active IPv4 subnets and merges OS neighbor/ARP entries when readable.
  Future<List<DiscoveredDevice>> discoverDevices({
    bool activeProbe = true,
  }) async {
    final interfaces = await _safeListInterfaces();
    final arpEntries = await _readProcNetArp();
    final byIp = <String, DiscoveredDevice>{};

    for (final entry in arpEntries) {
      byIp[entry.ipAddress] = entry;
    }

    if (activeProbe && interfaces.isNotEmpty) {
      final probed = await _probeLocalSubnets(interfaces);
      // Re-read ARP table after probing in case the OS populated new neighbor entries.
      final updatedArp = await _readProcNetArp();
      final macByIp = <String, ({String mac, String iface})>{
        for (final entry in updatedArp)
          if (entry.hasMacAddress)
            entry.ipAddress: (mac: entry.macAddress!, iface: entry.interfaceName),
      };

      for (final host in probed) {
        final arpMatch = macByIp[host.ipAddress];
        byIp[host.ipAddress] = DiscoveredDevice(
          ipAddress: host.ipAddress,
          macAddress: arpMatch?.mac ?? host.macAddress,
          interfaceName: arpMatch?.iface ?? host.interfaceName,
          isReachable: true,
        );
      }

      for (final entry in updatedArp) {
        byIp.putIfAbsent(entry.ipAddress, () => entry);
      }
    }

    final devices = byIp.values.toList()
      ..sort((a, b) => _compareIpv4(a.ipAddress, b.ipAddress));
    return devices;
  }

  /// Refreshes local neighbor/ARP cache by triggering a lightweight subnet probe.
  Future<List<DiscoveredDevice>> refreshArpCache() async {
    return discoverDevices(activeProbe: true);
  }

  Future<List<NetworkInterface>> _safeListInterfaces() async {
    try {
      return await _listInterfaces(
        includeLoopback: false,
        includeLinkLocal: false,
        type: InternetAddressType.IPv4,
      );
    } on SocketException {
      return const [];
    }
  }

  /// Safely parses Linux `/proc/net/arp` without executing any shell command.
  /// Returns an empty list on Windows/macOS/Android 10+ where access is restricted.
  Future<List<DiscoveredDevice>> _readProcNetArp() async {
    final file = File(arpTablePath);
    try {
      if (!await file.exists()) return const [];
      final lines = await file.readAsLines();
      if (lines.length <= 1) return const [];

      final results = <DiscoveredDevice>[];
      for (final line in lines.skip(1)) {
        final parts = line.trim().split(RegExp(r'\s+'));
        if (parts.length < 6) continue;
        final ip = parts[0];
        final mac = parts[3].toUpperCase();
        final device = parts[5];
        if (mac == '00:00:00:00:00:00' || ip.isEmpty) continue;
        results.add(
          DiscoveredDevice(
            ipAddress: ip,
            macAddress: mac,
            interfaceName: device,
            isReachable: true,
          ),
        );
      }
      return results;
    } on FileSystemException {
      return const [];
    }
  }

  Future<List<DiscoveredDevice>> _probeLocalSubnets(
    List<NetworkInterface> interfaces,
  ) async {
    final discovered = <DiscoveredDevice>[];
    final seenSubnets = <String>{};

    for (final iface in interfaces) {
      for (final addr in iface.addresses) {
        if (addr.type != InternetAddressType.IPv4 || addr.isLoopback) continue;
        final octets = addr.address.split('.');
        if (octets.length != 4) continue;
        final prefix = '${octets[0]}.${octets[1]}.${octets[2]}';
        if (!seenSubnets.add(prefix)) continue;

        final selfHost = int.tryParse(octets[3]) ?? -1;
        final hosts = <String>[
          for (var i = 1; i <= 254; i++)
            if (i != selfHost) '$prefix.$i',
        ];

        // Probe in bounded batches to avoid exhausting file descriptors.
        const batchSize = 32;
        for (var i = 0; i < hosts.length; i += batchSize) {
          final batch = hosts.sublist(
            i,
            i + batchSize > hosts.length ? hosts.length : i + batchSize,
          );
          final results = await Future.wait(
            batch.map((ip) => _probeHost(ip, iface.name)),
          );
          for (final item in results) {
            if (item != null) discovered.add(item);
          }
        }
      }
    }

    return discovered;
  }

  Future<DiscoveredDevice?> _probeHost(String ip, String ifaceName) async {
    for (final port in _probePorts) {
      Socket? socket;
      try {
        socket = await Socket.connect(
          ip,
          port,
          timeout: const Duration(milliseconds: 140),
        );
        return DiscoveredDevice(
          ipAddress: ip,
          interfaceName: ifaceName,
          isReachable: true,
        );
      } on SocketException catch (e) {
        // ECONNREFUSED means the host IP responded on the LAN with TCP RST!
        final osCode = e.osError?.errorCode;
        if (osCode == 111 || osCode == 61 || osCode == 10061) {
          return DiscoveredDevice(
            ipAddress: ip,
            interfaceName: ifaceName,
            isReachable: true,
          );
        }
      } on TimeoutException {
        // Continue checking next port or return null.
      } finally {
        socket?.destroy();
      }
    }
    return null;
  }

  int _compareIpv4(String a, String b) {
    final pa = a.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final pb = b.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    for (var i = 0; i < 4 && i < pa.length && i < pb.length; i++) {
      if (pa[i] != pb[i]) return pa[i].compareTo(pb[i]);
    }
    return a.compareTo(b);
  }
}
