import 'wake_mode.dart';

class AppSettings {
  const AppSettings({
    this.syncArpWithWake = false,
    this.internalNetwork = false,
    this.lastArpRefresh,
    this.defaultWakeMode = WakeMode.magic,
    this.defaultPort = 55559,
    this.defaultPacketCount = 1,
    this.routerHost = 'http://itshuaan.ddns.net/ubus',
    this.routerUbusPath = '/ubus',
    this.routerUser = 'assist',
    this.routerPassword = '',
    this.routerInsecureTls = false,
    this.requestTimeoutSeconds = 10,
    this.internalRouterHost = 'http://192.168.1.1/ubus',
    this.internalRouterUser = 'admin',
    this.internalRouterPassword = '',
  });

  /// Mirrors SettingsContext.jsx `syncArpWithWake`.
  final bool syncArpWithWake;
  /// Selects the LAN or internet connection profile.
  final bool internalNetwork;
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
  final String internalRouterHost;
  final String internalRouterUser;
  final String internalRouterPassword;

  String get activeRouterHost => internalNetwork ? internalRouterHost : routerHost;
  String get activeRouterUser => internalNetwork ? internalRouterUser : routerUser;
  String get activeRouterPassword => internalNetwork ? internalRouterPassword : routerPassword;

  bool get hasRouterConfig =>
      activeRouterHost.trim().isNotEmpty &&
      activeRouterUser.trim().isNotEmpty &&
      activeRouterPassword.isNotEmpty;

  AppSettings copyWith({
    bool? syncArpWithWake,
    bool? internalNetwork,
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
    String? internalRouterHost,
    String? internalRouterUser,
    String? internalRouterPassword,
  }) {
    return AppSettings(
      syncArpWithWake: syncArpWithWake ?? this.syncArpWithWake,
      internalNetwork: internalNetwork ?? this.internalNetwork,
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
      internalRouterHost: internalRouterHost ?? this.internalRouterHost,
      internalRouterUser: internalRouterUser ?? this.internalRouterUser,
      internalRouterPassword: internalRouterPassword ?? this.internalRouterPassword,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'syncArpWithWake': syncArpWithWake,
      'internalNetwork': internalNetwork,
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
      'internalRouterHost': internalRouterHost,
      'internalRouterUser': internalRouterUser,
      'internalRouterPassword': internalRouterPassword,
    };
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final port = json['defaultPort'] is int
        ? json['defaultPort'] as int
        : int.tryParse(json['defaultPort']?.toString() ?? '') ?? 55559;
    final count = json['defaultPacketCount'] is int
        ? json['defaultPacketCount'] as int
        : int.tryParse(json['defaultPacketCount']?.toString() ?? '') ?? 1;
    final timeout = json['requestTimeoutSeconds'] is int
        ? json['requestTimeoutSeconds'] as int
        : int.tryParse(json['requestTimeoutSeconds']?.toString() ?? '') ?? 10;

    return AppSettings(
      syncArpWithWake: json['syncArpWithWake'] == true,
      internalNetwork: json['internalNetwork'] == true,
      lastArpRefresh: json['lastArpRefresh'] != null
          ? DateTime.tryParse(json['lastArpRefresh'].toString())
          : null,
      defaultWakeMode: WakeMode.fromString(json['defaultWakeMode']?.toString()),
      defaultPort: (port >= 1 && port <= 65535) ? port : 55559,
      defaultPacketCount: count >= 1 ? count : 1,
      routerHost: json['routerHost']?.toString() ?? 'http://itshuaan.ddns.net/ubus',
      routerUbusPath: (json['routerUbusPath']?.toString().isNotEmpty ?? false)
          ? json['routerUbusPath'].toString()
          : '/ubus',
      routerUser: json['routerUser']?.toString() ?? 'assist',
      routerPassword: json['routerPassword']?.toString() ?? '',
      routerInsecureTls: json['routerInsecureTls'] == true,
      requestTimeoutSeconds: timeout >= 1 ? timeout : 10,
      internalRouterHost: json['internalRouterHost']?.toString() ?? 'http://192.168.1.1/ubus',
      internalRouterUser: json['internalRouterUser']?.toString() ?? 'admin',
      internalRouterPassword: json['internalRouterPassword']?.toString() ?? '',
    );
  }
}
