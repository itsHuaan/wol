import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dynamic_color/dynamic_color.dart';

import 'models/app_settings.dart';
import 'models/device.dart';
import 'repositories/device_repository.dart';
import 'repositories/settings_repository.dart';
import 'screens/dashboard_screen.dart';
import 'services/network_discovery_service.dart';
import 'services/wol_service.dart';
import 'theme/app_theme.dart';
import 'widgets/toast_overlay.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settingsRepository = SettingsRepository();
  var initialThemeMode = AppThemeMode.system;
  try {
    initialThemeMode = (await settingsRepository.loadSettings()).themeMode;
  } catch (_) {
    // Start with the system theme if local settings are unavailable.
  }
  runApp(
    WolApp(
      settingsRepository: settingsRepository,
      initialThemeMode: initialThemeMode,
    ),
  );
}

/// Headless entrypoint used by Android home-screen widget wake requests.
///
/// The widget starts a short-lived Flutter engine so it can execute the same
/// repository, settings, and [WolService] path used by the dashboard without
/// bringing the app UI to the foreground.
@pragma('vm:entry-point')
Future<void> widgetWakeEntrypoint() async {
  WidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.itshuaan.wol/widget_background');
  final deviceRepository = DeviceRepository();
  final settingsRepository = SettingsRepository();
  final wolService = WolService();

  channel.setMethodCallHandler((call) async {
    if (call.method != 'wakeDevice') {
      throw MissingPluginException('Unsupported widget method ${call.method}');
    }

    final deviceId = (call.arguments as Map?)?['deviceId']?.toString();
    final fullMode = (call.arguments as Map?)?['fullMode'];
    if (deviceId == null || deviceId.isEmpty) {
      return const {'success': false, 'message': 'Widget device is missing'};
    }

    try {
      final devices = await deviceRepository.loadDevices();
      Device? device;
      for (final candidate in devices) {
        if (candidate.id == deviceId) {
          device = candidate;
          break;
        }
      }
      if (device == null) {
        return const {'success': false, 'message': 'Device is no longer saved'};
      }

      final settings = await settingsRepository.loadSettings();
      final widgetSettings = fullMode is bool
          ? settings.copyWith(syncArpWithWake: fullMode)
          : settings;
      final result = await wolService.wakeDevice(
        device,
        settings: widgetSettings,
      );
      try {
        await deviceRepository.recordWake(device.id, at: result.transmittedAt);
      } catch (_) {
        // Packet dispatch succeeded; a history write must not report it failed.
      }
      return {
        'success': true,
        'message':
            'Wake packet sent to ${result.resolvedAddress}:${result.port}',
      };
    } catch (error) {
      final message = error.toString().trim();
      return {
        'success': false,
        'message': message.isEmpty ? 'Wake request failed' : message,
      };
    }
  });

  // The Android service waits for this handshake before invoking wakeDevice.
  await channel.invokeMethod<void>('engineReady');
}

class WolApp extends StatefulWidget {
  WolApp({
    super.key,
    DeviceRepository? deviceRepository,
    SettingsRepository? settingsRepository,
    WolService? wolService,
    NetworkDiscoveryService? discoveryService,
    this.initialThemeMode = AppThemeMode.system,
  }) : deviceRepository = deviceRepository ?? DeviceRepository(),
       settingsRepository = settingsRepository ?? SettingsRepository(),
       wolService = wolService ?? WolService(),
       discoveryService = discoveryService ?? NetworkDiscoveryService();

  final DeviceRepository deviceRepository;
  final SettingsRepository settingsRepository;
  final WolService wolService;
  final NetworkDiscoveryService discoveryService;
  final AppThemeMode initialThemeMode;

  @override
  State<WolApp> createState() => _WolAppState();
}

class _WolAppState extends State<WolApp> {
  final ToastController _toastController = ToastController();
  late AppThemeMode _themeMode;

  @override
  void initState() {
    super.initState();
    _themeMode = widget.initialThemeMode;
  }

  void _handleThemeModeChanged(AppThemeMode mode) {
    if (_themeMode == mode || !mounted) return;
    setState(() => _themeMode = mode);
  }

  @override
  void dispose() {
    _toastController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) {
        final followsDevice = _themeMode == AppThemeMode.system;
        return MaterialApp(
          title: 'WoL',
          debugShowCheckedModeBanner: false,
          theme: followsDevice && lightDynamic != null
              ? AppTheme.fromColorScheme(lightDynamic)
              : AppTheme.light(),
          darkTheme: followsDevice && darkDynamic != null
              ? AppTheme.fromColorScheme(darkDynamic)
              : AppTheme.dark(),
          themeMode: _themeMode.materialThemeMode,
          builder: (context, child) {
            final theme = Theme.of(context);
            final isDark = theme.brightness == Brightness.dark;
            final overlayStyle = SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: isDark
                  ? Brightness.light
                  : Brightness.dark,
              statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
              systemNavigationBarColor: theme.colorScheme.surfaceContainer,
              systemNavigationBarDividerColor: Colors.transparent,
              systemNavigationBarIconBrightness: isDark
                  ? Brightness.light
                  : Brightness.dark,
              systemNavigationBarContrastEnforced: false,
            );
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: overlayStyle,
              child: ToastOverlay(
                controller: _toastController,
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
          home: DashboardScreen(
            deviceRepository: widget.deviceRepository,
            settingsRepository: widget.settingsRepository,
            wolService: widget.wolService,
            discoveryService: widget.discoveryService,
            toastController: _toastController,
            onThemeModeChanged: _handleThemeModeChanged,
          ),
        );
      },
    );
  }
}
