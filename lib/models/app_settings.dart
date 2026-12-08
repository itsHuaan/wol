import 'wake_mode.dart';

class AppSettings {
  const AppSettings({
    this.syncArpWithWake = false,
    this.lastArpRefresh,
    this.defaultWakeMode = WakeMode.magic,
    this.defaultPort = 9,
    this.defaultPacketCount = 1,
    this.routerHost = '',
    this.routerUbusPath = '/ubus',
    this.routerUser = '',
    this.routerPassword = '',
    this.routerInsecureTls = false,
    this.requestTimeoutSeconds = 10,
  });

  /// Mirrors SettingsContext.jsx `syncArpWithWake`.
  final bool syncArpWithWake;
  final DateTime? lastArpRefresh;

  /// Default parameters mirroring wake-pc.sh flags (`--mode`, `--port`, `--count`).
  final WakeMode defaultWakeMode;
  final int defaultPort;
  final int defaultPacketCount;

  /// Optional OpenWrt ubus settings used only when WakeMode.full is selected.
  final String routerHost;
  final String routerUbusPath;
  final String routerUser;
  final String routerPassword;
  final bool routerInsecureTls;
  final int requestTimeoutSeconds;

  bool get hasRouterConfig =>
      routerHost.trim().isNotEmpty &&
      routerUser.trim().isNotEmpty &&
      routerPassword.isNotEmpty;

  AppSettings copyWith({
    bool? syncArpWithWake,
    DateTime? lastArpRefresh,
    bool clearLastArpRefresh = false,
    WakeMode? defaultWakeMode,
    int? defaultPort,
    int? defaultPacketCount,
    String? routerHost,
    String? routerUbusPath,
    String? routerUser,
    String? routerPassword,
    bool? routerInsecureTls,
    int? requestTimeoutSeconds,
  }) {
    return AppSettings(
      syncArpWithWake: syncArpWithWake ?? this.syncArpWithWake,
      lastArpRefresh:
          clearLastArpRefresh ? null : (lastArpRefresh ?? this.lastArpRefresh),
      defaultWakeMode: defaultWakeMode ?? this.defaultWakeMode,
      defaultPort: defaultPort ?? this.defaultPort,
      defaultPacketCount: defaultPacketCount ?? this.defaultPacketCount,
      routerHost: routerHost ?? this.routerHost,
      routerUbusPath: routerUbusPath ?? this.routerUbusPath,
      routerUser: routerUser ?? this.routerUser,
      routerPassword: routerPassword ?? this.routerPassword,
      routerInsecureTls: routerInsecureTls ?? this.routerInsecureTls,
      requestTimeoutSeconds: requestTimeoutSeconds ?? this.requestTimeoutSeconds,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'syncArpWithWake': syncArpWithWake,
      if (lastArpRefresh != null)
        'lastArpRefresh': lastArpRefresh!.toIso8601String(),
      'defaultWakeMode': defaultWakeMode.wireValue,
      'defaultPort': defaultPort,
      'defaultPacketCount': defaultPacketCount,
      'routerHost': routerHost,
      'routerUbusPath': routerUbusPath,
      'routerUser': routerUser,
      'routerPassword': routerPassword,
      'routerInsecureTls': routerInsecureTls,
      'requestTimeoutSeconds': requestTimeoutSeconds,
    };
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final port = json['defaultPort'] is int
        ? json['defaultPort'] as int
        : int.tryParse(json['defaultPort']?.toString() ?? '') ?? 9;
    final count = json['defaultPacketCount'] is int
        ? json['defaultPacketCount'] as int
        : int.tryParse(json['defaultPacketCount']?.toString() ?? '') ?? 1;
    final timeout = json['requestTimeoutSeconds'] is int
        ? json['requestTimeoutSeconds'] as int
        : int.tryParse(json['requestTimeoutSeconds']?.toString() ?? '') ?? 10;

    return AppSettings(
      syncArpWithWake: json['syncArpWithWake'] == true,
      lastArpRefresh: json['lastArpRefresh'] != null
          ? DateTime.tryParse(json['lastArpRefresh'].toString())
          : null,
      defaultWakeMode: WakeMode.fromString(json['defaultWakeMode']?.toString()),
      defaultPort: (port >= 1 && port <= 65535) ? port : 9,
      defaultPacketCount: count >= 1 ? count : 1,
      routerHost: json['routerHost']?.toString() ?? '',
      routerUbusPath: (json['routerUbusPath']?.toString().isNotEmpty ?? false)
          ? json['routerUbusPath'].toString()
          : '/ubus',
      routerUser: json['routerUser']?.toString() ?? '',
      routerPassword: json['routerPassword']?.toString() ?? '',
      routerInsecureTls: json['routerInsecureTls'] == true,
      requestTimeoutSeconds: timeout >= 1 ? timeout : 10,
    );
  }
}
