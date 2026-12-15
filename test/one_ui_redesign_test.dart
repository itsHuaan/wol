import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wol/main.dart';
import 'package:wol/models/app_settings.dart';
import 'package:wol/models/device.dart';
import 'package:wol/models/discovered_device.dart';
import 'package:wol/models/wol_result.dart';
import 'package:wol/repositories/device_repository.dart';
import 'package:wol/repositories/local_storage.dart';
import 'package:wol/repositories/settings_repository.dart';
import 'package:wol/services/network_discovery_service.dart';
import 'package:wol/services/wol_service.dart';
import 'package:wol/theme/app_theme.dart';

class _StubWolService extends WolService {
  bool shouldFail = false;
  final List<Device> wokenDevices = [];

  @override
  Future<WolTransmissionResult> wakeDevice(
    Device device, {
    required AppSettings settings,
  }) async {
    if (shouldFail) {
      throw const WolException('Simulated network failure');
    }
    wokenDevices.add(device);
    return WolTransmissionResult(
      macAddress: device.macAddress,
      targetHost: device.host,
      resolvedAddress: device.host == '255.255.255.255'
          ? '255.255.255.255'
          : '192.168.1.255',
      port: device.port,
      packetSizeBytes: 102,
      packetsAttempted: device.packetCount,
      packetsSent: device.packetCount,
      broadcastEnabled: true,
      routerPortForwardApplied: false,
      transmittedAt: DateTime.now(),
    );
  }
}

class _StubDiscoveryService extends NetworkDiscoveryService {
  int scanCount = 0;

  @override
  Future<List<LocalSubnetInfo>> getLocalSubnets() async {
    return const [
      LocalSubnetInfo(
        interfaceName: 'eth0',
        localIp: '192.168.1.10',
        subnetCidr: '192.168.1.0/24',
        broadcastIp: '192.168.1.255',
      ),
    ];
  }

  @override
  Future<List<DiscoveredDevice>> discoverDevices({
    bool activeProbe = true,
  }) async {
    scanCount++;
    return const [
      DiscoveredDevice(
        ipAddress: '192.168.1.50',
        macAddress: 'AA:BB:CC:DD:EE:FF',
        interfaceName: 'eth0',
      ),
      DiscoveredDevice(
        ipAddress: '192.168.1.60',
        macAddress: '11:22:33:44:55:66',
        interfaceName: 'eth0',
      ),
    ];
  }

  @override
  Future<List<DiscoveredDevice>> refreshArpCache() async {
    return const [
      DiscoveredDevice(
        ipAddress: '192.168.1.50',
        macAddress: 'AA:BB:CC:DD:EE:FF',
        interfaceName: 'eth0',
      ),
    ];
  }
}

void main() {
  Widget buildApp({
    required DeviceRepository deviceRepo,
    required SettingsRepository settingsRepo,
    _StubWolService? wolService,
    _StubDiscoveryService? discoveryService,
  }) {
    return WolApp(
      deviceRepository: deviceRepo,
      settingsRepository: settingsRepo,
      wolService: wolService ?? _StubWolService(),
      discoveryService: discoveryService ?? _StubDiscoveryService(),
    );
  }

  testWidgets(
    'desktop page-driven Add, Edit, Wake, and Delete workflows preserve behavior',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final storage = MemoryLocalStorage();
      final deviceRepo = DeviceRepository(storage: storage);
      final settingsRepo = SettingsRepository(storage: storage);
      final wolService = _StubWolService();

      await tester.pumpWidget(
        buildApp(
          deviceRepo: deviceRepo,
          settingsRepo: settingsRepo,
          wolService: wolService,
        ),
      );
      await tester.pumpAndSettle();

      // Sidebar destinations and empty state
      expect(find.text('WOL'), findsOneWidget);
      expect(find.text('Devices'), findsWidgets);
      expect(find.text('Discover'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('No saved devices yet'), findsOneWidget);

      // Navigate to dedicated Add Device page
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('New Device'), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);

      // Validation errors appear when submitting empty required fields
      await tester.tap(find.text('Add Device').last);
      await tester.pumpAndSettle();
      expect(find.text('Enter a name for this device'), findsOneWidget);
      expect(
        find.text('Enter a valid 12-character MAC (e.g. AA:BB:CC:DD:EE:FF)'),
        findsOneWidget,
      );

      // Fill valid device details including LAN scope & advanced packet count
      await tester.enterText(
        find.widgetWithText(TextField, 'e.g. Office PC or Home NAS'),
        'homelab-nas',
      );
      await tester.enterText(
        find.widgetWithText(TextField, '00:11:22:33:44:55'),
        'd85ed3996074',
      );
      await tester.tap(find.text('LAN · Local network'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Advanced options'));
      await tester.tap(find.text('Advanced options'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, '1'), '3');

      await tester.tap(find.text('Add Device').last);
      await tester.pumpAndSettle();

      expect(find.text('homelab-nas'), findsOneWidget);
      expect(find.text('Direct Target · Port 55559'), findsOneWidget);
      expect(find.text('LAN'), findsOneWidget);
      expect(find.text('3x packets'), findsOneWidget);
      expect(find.text('D8:5E:D3:99:60:74'), findsOneWidget);

      // Failed wake must not mark Packet Sent
      wolService.shouldFail = true;
      await tester.tap(find.text('Wake Device'));
      await tester.pumpAndSettle();
      expect(find.text('Packet Sent'), findsNothing);
      expect(find.textContaining('Simulated network failure'), findsOneWidget);

      // Successful wake updates status and records timestamp
      wolService.shouldFail = false;
      await tester.tap(find.text('Wake Device'));
      await tester.pump();
      expect(wolService.wokenDevices, hasLength(1));
      expect(find.text('Packet Sent'), findsOneWidget);
      expect(find.text('Just now'), findsOneWidget);

      // Edit via popup menu -> Edit Device page
      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit device'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Device'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'e.g. Office PC or Home NAS'),
        'studio-rig',
      );
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
      expect(find.text('studio-rig'), findsOneWidget);

      // Delete via confirmation dialog
      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Device'), findsOneWidget);
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(find.text('No saved devices yet'), findsOneWidget);

      await tester.pump(const Duration(seconds: 6));
    },
  );

  testWidgets(
    'mobile bottom navigation, back navigation, wake view, and Settings page preserve state',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final storage = MemoryLocalStorage();
      final deviceRepo = DeviceRepository(storage: storage);
      await deviceRepo.addDevice(
        name: 'Workstation',
        macAddress: 'D8:5E:D3:99:60:74',
        host: '192.168.1.255',
        port: 9,
      );
      await deviceRepo.addDevice(
        name: 'Media Server',
        macAddress: '00:11:22:33:44:55',
        host: '255.255.255.255',
        port: 9,
      );
      final settingsRepo = SettingsRepository(storage: storage);
      final wolService = _StubWolService();

      await tester.pumpWidget(
        buildApp(
          deviceRepo: deviceRepo,
          settingsRepo: settingsRepo,
          wolService: wolService,
        ),
      );
      await tester.pumpAndSettle();

      // Switch selected device via One UI bottom sheet picker on mobile wake view
      expect(find.text('Workstation'), findsOneWidget);
      expect(find.text('Media Server'), findsNothing);
      await tester.tap(find.text('Workstation'));
      await tester.pumpAndSettle();
      expect(find.text('Target device'), findsOneWidget);
      await tester.tap(find.text('Media Server'));
      await tester.pumpAndSettle();
      expect(find.text('255.255.255.255 · UDP 9'), findsOneWidget);
      expect(find.text('00:11:22:33:44:55'), findsOneWidget);

      // Mobile overflow menu contains Edit device, Copy MAC, and Delete safely tucked away
      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Edit device'), findsOneWidget);
      expect(find.text('Copy MAC'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // Open Settings page from bottom navigation bar, edit, and cancel -> preserves Media Server selection & discards edits
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Router integration'), findsOneWidget);

      await tester.tap(find.text('LAN'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'http://192.168.1.1'),
        'http://10.0.0.1',
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Still on Media Server after returning from Settings
      expect(find.text('Media Server'), findsOneWidget);

      // Re-open Settings, validate timeout, and save TLS + router changes
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, '10'), '99');
      await tester.tap(find.text('Save Settings'));
      await tester.pumpAndSettle();
      expect(find.text('1–60s'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextField, '10'), '15');
      await tester.ensureVisible(
        find.text('Allow self-signed HTTPS certificates'),
      );
      await tester.tap(find.text('Allow self-signed HTTPS certificates'));
      await tester.pump();
      await tester.tap(find.text('Save Settings'));
      await tester.pumpAndSettle();

      final savedSettings = await settingsRepo.loadSettings();
      expect(savedSettings.requestTimeoutSeconds, 15);
      expect(savedSettings.routerInsecureTls, isTrue);

      // Toggle wake mode on dashboard header and verify ARP refresh bar hides/shows
      expect(find.text('Refresh ARP cache').hitTestable(), findsOneWidget);
      expect(find.bySemanticsLabel('Wake mode'), findsOneWidget);
      await tester.tap(find.text('PACKET'));
      await tester.pumpAndSettle();
      expect(find.text('FULL'), findsOneWidget);
      expect(find.text('Refresh ARP cache').hitTestable(), findsNothing);
      expect((await settingsRepo.loadSettings()).syncArpWithWake, isTrue);

      // Wake selected device on mobile
      await tester.tap(find.byIcon(Icons.power_settings_new).last);
      await tester.pump();
      expect(wolService.wokenDevices, hasLength(1));
      expect(wolService.wokenDevices.single.name, 'Media Server');

      await tester.pump(const Duration(seconds: 6));
    },
  );

  testWidgets(
    'DiscoverPage scans, rescans, and pre-fills Add Device page cleanly',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(820, 760));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final storage = MemoryLocalStorage();
      final deviceRepo = DeviceRepository(storage: storage);
      final settingsRepo = SettingsRepository(storage: storage);
      final discoveryService = _StubDiscoveryService();

      await tester.pumpWidget(
        buildApp(
          deviceRepo: deviceRepo,
          settingsRepo: settingsRepo,
          discoveryService: discoveryService,
        ),
      );
      await tester.pumpAndSettle();

      // Open Discovery page via tablet rail
      await tester.tap(find.byTooltip('Discover'));
      await tester.pumpAndSettle();

      expect(find.text('Scan Local Network'), findsOneWidget);
      expect(find.text('192.168.1.50'), findsOneWidget);
      expect(find.text('192.168.1.60'), findsOneWidget);
      expect(discoveryService.scanCount, 1);

      // Rescan triggers discovery again
      await tester.tap(find.text('Rescan'));
      await tester.pumpAndSettle();
      expect(discoveryService.scanCount, 2);

      // Select discovered device -> pops DiscoverPage and opens Add Device prefilled
      await tester.tap(find.text('Select').first);
      await tester.pumpAndSettle();

      expect(find.text('New Device'), findsOneWidget);
      expect(find.text('AA:BB:CC:DD:EE:FF'), findsOneWidget);
      expect(find.text('192.168.1.50'), findsWidgets);

      await tester.enterText(
        find.widgetWithText(TextField, 'e.g. Office PC or Home NAS'),
        'lab-node',
      );
      await tester.tap(find.text('Add Device').last);
      await tester.pumpAndSettle();

      expect(find.text('lab-node'), findsOneWidget);
      expect(find.text('192.168.1.50:55559'), findsOneWidget);

      await tester.pump(const Duration(seconds: 6));
    },
  );

  testWidgets('supports both light and dark One UI themes without errors', (
    WidgetTester tester,
  ) async {
    final lightTheme = AppTheme.light();
    final darkTheme = AppTheme.dark();

    expect(lightTheme.brightness, Brightness.light);
    expect(darkTheme.brightness, Brightness.dark);
    expect(lightTheme.extension<OneUiColors>(), isNotNull);
    expect(darkTheme.extension<OneUiColors>(), isNotNull);
  });
}
