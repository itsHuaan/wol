import 'wake_mode.dart';

class Device {
  const Device({
    required this.id,
    required this.name,
    required this.macAddress,
    this.host = '255.255.255.255',
    this.port = 9,
    this.internalPort,
    this.packetCount = 1,
    this.wakeMode = WakeMode.magic,
    this.internalNetwork = false,
    this.createdAt,
    this.updatedAt,
    this.lastWokenAt,
  });

  final String id;
  final String name;
  final String macAddress;

  /// Destination IPv4/IPv6 address, broadcast address, or DDNS hostname.
  final String host;

  /// Destination UDP port used by the application when sending the magic packet.
  final int port;

  /// Optional internal LAN target port for documentation/reference when forwarding
  /// an external WAN port (e.g. external port 55559 -> internal port 9).
  final int? internalPort;

  /// Number of magic packets sent per wake attempt (`--count` in wake-pc.sh).
  final int packetCount;

  /// Whether to send magic packet only or execute router ubus port-forwarding first.
  final WakeMode wakeMode;

  /// Whether this device uses the local LAN router profile (false uses WAN).
  final bool internalNetwork;

  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? lastWokenAt;

  Device copyWith({
    String? id,
    String? name,
    String? macAddress,
    String? host,
    int? port,
    int? internalPort,
    bool clearInternalPort = false,
    int? packetCount,
    WakeMode? wakeMode,
    bool? internalNetwork,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? lastWokenAt,
    bool clearLastWokenAt = false,
  }) {
    return Device(
      id: id ?? this.id,
      name: name ?? this.name,
      macAddress: macAddress ?? this.macAddress,
      host: host ?? this.host,
      port: port ?? this.port,
      internalPort: clearInternalPort ? null : (internalPort ?? this.internalPort),
      packetCount: packetCount ?? this.packetCount,
      wakeMode: wakeMode ?? this.wakeMode,
      internalNetwork: internalNetwork ?? this.internalNetwork,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lastWokenAt: clearLastWokenAt ? null : (lastWokenAt ?? this.lastWokenAt),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'macAddress': macAddress,
      'host': host,
      'port': port,
      if (internalPort != null) 'internalPort': internalPort,
      'packetCount': packetCount,
      'wakeMode': wakeMode.wireValue,
      'internalNetwork': internalNetwork,
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
      if (lastWokenAt != null) 'lastWokenAt': lastWokenAt!.toIso8601String(),
    };
  }

  factory Device.fromJson(Map<String, dynamic> json) {
    final rawPort = json['port'];
    final parsedPort = rawPort is int
        ? rawPort
        : int.tryParse(rawPort?.toString() ?? '') ?? 9;

    final rawInternalPort = json['internalPort'];
    final parsedInternalPort = rawInternalPort is int
        ? rawInternalPort
        : int.tryParse(rawInternalPort?.toString() ?? '');

    final rawCount = json['packetCount'];
    final parsedCount = rawCount is int
        ? rawCount
        : int.tryParse(rawCount?.toString() ?? '') ?? 1;

    return Device(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      macAddress: json['macAddress']?.toString() ?? '',
      host: (json['host']?.toString().trim().isNotEmpty ?? false)
          ? json['host'].toString().trim()
          : '255.255.255.255',
      port: parsedPort,
      internalPort: parsedInternalPort,
      packetCount: parsedCount < 1 ? 1 : parsedCount,
      wakeMode: WakeMode.fromString(json['wakeMode']?.toString()),
      internalNetwork: json['internalNetwork'] == true,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
      lastWokenAt: json['lastWokenAt'] != null
          ? DateTime.tryParse(json['lastWokenAt'].toString())
          : null,
    );
  }
}
