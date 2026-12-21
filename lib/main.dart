import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'models/app_settings.dart';
import 'repositories/device_repository.dart';
import 'repositories/settings_repository.dart';
import 'screens/dashboard_screen.dart';
import 'services/network_discovery_service.dart';
import 'services/wol_service.dart';
import 'theme/app_theme.dart';
import 'widgets/toast_overlay.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(WolApp());
}

class WolApp extends StatefulWidget {
  WolApp({
    super.key,
    DeviceRepository? deviceRepository,
    SettingsRepository? settingsRepository,
    WolService? wolService,
    NetworkDiscoveryService? discoveryService,
  }) : deviceRepository = deviceRepository ?? DeviceRepository(),
       settingsRepository = settingsRepository ?? SettingsRepository(),
       wolService = wolService ?? WolService(),
       discoveryService = discoveryService ?? NetworkDiscoveryService();

  final DeviceRepository deviceRepository;
  final SettingsRepository settingsRepository;
  final WolService wolService;
  final NetworkDiscoveryService discoveryService;

  @override
  State<WolApp> createState() => _WolAppState();
}

class _WolAppState extends State<WolApp> {
  final ToastController _toastController = ToastController();
  AppThemeMode _themeMode = AppThemeMode.system;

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
    return MaterialApp(
      title: 'WoL',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: _themeMode.materialThemeMode,
      builder: (context, child) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final overlayStyle = SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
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
  }
}
