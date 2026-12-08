import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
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

class _StubWolService extends WolService {
  final List<Device> wokenDevices = [];

  @override
  Future<WolTransmissionResult> wakeDevice(
    Device device, {
    required AppSettings settings,
  }) async {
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
  @override
  Future<List<DiscoveredDevice>> discoverDevices({bool activeProbe = true}) async {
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
  Widget buildTestApp({
    required Size size,
    DeviceRepository? deviceRepo,
    SettingsRepository? settingsRepo,
    _StubWolService? wolService,
  }) {
    final storage = MemoryLocalStorage();
    return MediaQuery(
      data: MediaQueryData(size: size),
      child: WolApp(
        deviceRepository: deviceRepo ?? DeviceRepository(storage: storage),
        settingsRepository: settingsRepo ?? SettingsRepository(storage: storage),
        wolService: wolService ?? _StubWolService(),
        discoveryService: _StubDiscoveryService(),
      ),
    );
  }

  testWidgets('renders empty state, registers device, and wakes on desktop',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final storage = MemoryLocalStorage();
    final deviceRepo = DeviceRepository(storage: storage);
    final settingsRepo = SettingsRepository(storage: storage);
    final wolService = _StubWolService();

    await tester.pumpWidget(
      buildTestApp(
        size: const Size(1280, 800),
        deviceRepo: deviceRepo,
        settingsRepo: settingsRepo,
        wolService: wolService,
      ),
    );
    await tester.pumpAndSettle();

    // Empty state matches ReactJS Dashboard.jsx
    expect(find.text('WOL'), findsOneWidget);
    expect(find.text('No devices on the rail'), findsOneWidget);
    expect(find.text('Register First Device'), findsOneWidget);
    expect(find.textContaining('arp cache'), findsOneWidget);

    // Open Register Device modal
    await tester.tap(find.text('Register Device'));
    await tester.pumpAndSettle();

    expect(find.text('New Device'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'e.g. homelab-nas'),
      'homelab-nas',
    );
    await tester.enterText(
      find.widgetWithText(TextField, '00:11:22:33:44:55'),
      'd85ed3996074',
    );
    await tester.pump();

    expect(find.text('D8:5E:D3:99:60:74'), findsOneWidget);

    // Submit form (appears in modal header button)
    await tester.tap(find.text('Register Device').last);
    await tester.pumpAndSettle();

    // Desktop DeviceCard rendered
    expect(find.text('homelab-nas'), findsOneWidget);
    expect(find.text('D8:5E:D3:99:60:74'), findsOneWidget);
    expect(find.text('255.255.255.255:9'), findsOneWidget);
    expect(find.text('WAKE'), findsOneWidget);

    // Trigger wake
    await tester.tap(find.text('WAKE'));
    await tester.pump();

    expect(wolService.wokenDevices.length, 1);
    expect(find.text('SENT'), findsOneWidget);
    expect(find.textContaining('power state unverified'), findsOneWidget);

    // Advance timers so card resets and toasts dismiss cleanly
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('renders radial MobileWakeView on narrow screen and settings toggle',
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
    final settingsRepo = SettingsRepository(storage: storage);
    final wolService = _StubWolService();

    await tester.pumpWidget(
      buildTestApp(
        size: const Size(390, 844),
        deviceRepo: deviceRepo,
        settingsRepo: settingsRepo,
        wolService: wolService,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('TARGET DEVICE'), findsOneWidget);
    expect(find.text('Workstation'), findsOneWidget);
    expect(find.text('STANDBY'), findsOneWidget);

    // Open SettingsModal and toggle Sync ARP Refresh with Wake
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Sync ARP Refresh with Wake'), findsOneWidget);
    await tester.tap(find.text('Sync ARP Refresh with Wake'));
    await tester.pump();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // Footer ArpRefreshBar should now be hidden
    expect(find.textContaining('arp cache'), findsNothing);

    // Tap radial power button
    await tester.tap(find.byIcon(Icons.power_settings_new));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('TRANSMITTING'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1600));
    expect(find.text('PACKET SENT'), findsOneWidget);
    expect(wolService.wokenDevices.length, 1);

    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('DiscoverModal pre-fills DeviceFormModal and ConfirmDialog deletes',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final storage = MemoryLocalStorage();
    final deviceRepo = DeviceRepository(storage: storage);
    final settingsRepo = SettingsRepository(storage: storage);

    await tester.pumpWidget(
      buildTestApp(
        size: const Size(1280, 800),
        deviceRepo: deviceRepo,
        settingsRepo: settingsRepo,
      ),
    );
    await tester.pumpAndSettle();

    // Open Discover Devices modal
    await tester.tap(find.text('Discover Devices'));
    await tester.pumpAndSettle();

    expect(find.text('192.168.1.50'), findsOneWidget);
    expect(find.textContaining('AA:BB:CC:DD:EE:FF'), findsOneWidget);

    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();

    // DeviceFormModal opens pre-filled with discovered IP and MAC
    expect(find.text('New Device'), findsOneWidget);
    expect(find.text('AA:BB:CC:DD:EE:FF'), findsOneWidget);
    expect(find.text('192.168.1.50'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'e.g. homelab-nas'),
      'lab-node',
    );
    await tester.tap(find.text('Register Device').last);
    await tester.pumpAndSettle();

    expect(find.text('lab-node'), findsOneWidget);

    // Delete via DeviceCard 3-dot menu + ConfirmDialog
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Delete Device'), findsOneWidget);
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();

    expect(find.text('No devices on the rail'), findsOneWidget);

    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('continuous window resizing across breakpoints causes zero exceptions',
      (WidgetTester tester) async {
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
      name: 'NAS',
      macAddress: '00:11:22:33:44:55',
      host: '255.255.255.255',
      port: 9,
    );
    final settingsRepo = SettingsRepository(storage: storage);

    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpWidget(
      WolApp(
        deviceRepository: deviceRepo,
        settingsRepository: settingsRepo,
        wolService: _StubWolService(),
        discoveryService: _StubDiscoveryService(),
      ),
    );
    await tester.pumpAndSettle();

    // Sweep through minimum, small, sm(640), md(768), lg(1024), xl(1280), maximized(1920),
    // and back down continuously with mid-animation frame pumps.
    const sizes = <Size>[
      Size(260, 320), // minimum
      Size(390, 600), // small
      Size(635, 700), // just below sm
      Size(640, 700), // at sm breakpoint (triggers WolButton icon -> normal)
      Size(645, 700),
      Size(638, 700), // back below sm mid-animation
      Size(767, 720), // just below md (MobileWakeView)
      Size(768, 720), // at md breakpoint (2-col DeviceCard grid)
      Size(1024, 768), // lg (3-col)
      Size(1280, 800), // normal / xl (4-col)
      Size(1920, 1080), // maximized
      // Continuous vertical shrinking & expansion
      Size(1280, 600),
      Size(1280, 400),
      Size(1280, 260),
      Size(1280, 900),
      // Sweep back down to mobile
      Size(900, 700),
      Size(700, 700),
      Size(500, 700),
      Size(320, 480),
    ];

    for (final size in sizes) {
      await tester.binding.setSurfaceSize(size);
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull, reason: 'Failed at $size');
    }

    await tester.pumpAndSettle();
    expect(find.text('TARGET DEVICE'), findsOneWidget);

    // Return to desktop width and verify grid cards remain visible
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpAndSettle();
    expect(find.text('Workstation'), findsOneWidget);
    expect(find.text('NAS'), findsOneWidget);
  });
}
