import 'wake_mode.dart';

enum AppThemeMode {
  system,
  dark,
  light;

  String get wireValue => name;

  static AppThemeMode fromString(String? value) {
    return switch (value?.toLowerCase()) {
      'dark' => AppThemeMode.dark,
      'light' => AppThemeMode.light,
      'device' || 'system' => AppThemeMode.system,
      _ => AppThemeMode.system,
    };
  }
}

class AppSettings {
  const AppSettings({
    this.themeMode = AppThemeMode.system,
    this.syncArpWithWake = false,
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

  final AppThemeMode themeMode;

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
  final String internalRouterHost;
  final String internalRouterUser;
  final String internalRouterPassword;

  String routerHostFor(bool internal) => internal ? internalRouterHost : routerHost;
  String routerUserFor(bool internal) => internal ? internalRouterUser : routerUser;
  String routerPasswordFor(bool internal) => internal ? internalRouterPassword : routerPassword;
  bool hasRouterConfigFor(bool internal) =>
      routerHostFor(internal).trim().isNotEmpty &&
      routerUserFor(internal).trim().isNotEmpty &&
      routerPasswordFor(internal).isNotEmpty;

  AppSettings copyWith({
    AppThemeMode? themeMode,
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
    String? internalRouterHost,
    String? internalRouterUser,
    String? internalRouterPassword,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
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
      internalRouterHost: internalRouterHost ?? this.internalRouterHost,
      internalRouterUser: internalRouterUser ?? this.internalRouterUser,
      internalRouterPassword: internalRouterPassword ?? this.internalRouterPassword,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'themeMode': themeMode.wireValue,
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
      themeMode: AppThemeMode.fromString(json['themeMode']?.toString()),
      syncArpWithWake: json['syncArpWithWake'] == true,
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
