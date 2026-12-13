import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wol/main.dart';
import 'package:wol/models/app_settings.dart';
import 'package:wol/models/device.dart';
import 'package:wol/models/discovered_device.dart';
import 'package:wol/models/wake_mode.dart';
import 'package:wol/models/wol_result.dart';
import 'package:wol/repositories/device_repository.dart';
import 'package:wol/repositories/local_storage.dart';
import 'package:wol/repositories/settings_repository.dart';
import 'package:wol/services/network_discovery_service.dart';
import 'package:wol/services/wol_service.dart';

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
        settingsRepository:
            settingsRepo ?? SettingsRepository(storage: storage),
        wolService: wolService ?? _StubWolService(),
        discoveryService: _StubDiscoveryService(),
      ),
    );
  }

  testWidgets(
    'renders empty state, adds device, and wakes cleanly on desktop',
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

      expect(find.text('WOL'), findsOneWidget);
      expect(find.text('No saved devices yet'), findsOneWidget);
      expect(find.text('Add First Device'), findsOneWidget);
      expect(find.text('Scan Local Network'), findsOneWidget);

      // Open Add Device modal
      await tester.tap(find.text('Add Device'));
      await tester.pumpAndSettle();

      expect(find.text('New Device'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'e.g. Office PC or Home NAS'),
        'homelab-nas',
      );
      await tester.enterText(
        find.widgetWithText(TextField, '00:11:22:33:44:55'),
        'd85ed3996074',
      );
      await tester.pump();

      expect(find.text('D8:5E:D3:99:60:74'), findsOneWidget);

      await tester.tap(find.text('Add Device').last);
      await tester.pumpAndSettle();

      expect(find.text('homelab-nas'), findsOneWidget);
      expect(find.text('Direct Target · Port 55559'), findsOneWidget);
      expect(find.text('D8:5E:D3:99:60:74'), findsOneWidget);
      expect(find.text('itshuaan.ddns.net:55559'), findsOneWidget);
      expect(find.text('Not sent yet'), findsOneWidget);
      expect(find.text('Wake Device'), findsOneWidget);

      // Failed wake must not show "Packet Sent"
      wolService.shouldFail = true;
      await tester.tap(find.text('Wake Device'));
      await tester.pumpAndSettle();

      expect(find.text('Packet Sent'), findsNothing);
      expect(find.textContaining('Simulated network failure'), findsOneWidget);

      // Successful wake updates status and records last wake time
      wolService.shouldFail = false;
      await tester.tap(find.text('Wake Device'));
      await tester.pump();

      expect(wolService.wokenDevices.length, 1);
      expect(find.text('Packet Sent'), findsOneWidget);
      expect(find.text('Just now'), findsOneWidget);
      expect(
        find.textContaining('Target power state is not reported by WoL'),
        findsOneWidget,
      );

      // Advance timers so card resets and toasts dismiss cleanly
      await tester.pump(const Duration(seconds: 6));
    },
  );

  testWidgets(
    'mobile device selection, setup guide, and settings work on narrow screen',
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
        buildTestApp(
          size: const Size(390, 844),
          deviceRepo: deviceRepo,
          settingsRepo: settingsRepo,
          wolService: wolService,
        ),
      );
      await tester.pumpAndSettle();

      // Both devices are immediately visible with clear Wake buttons
      expect(find.text('Workstation'), findsOneWidget);
      expect(find.text('Media Server'), findsNothing);
      expect(find.text('Wake Device'), findsNothing);
      await tester.tap(find.text('Workstation'));
      await tester.pumpAndSettle();
      expect(find.text('Media Server'), findsOneWidget);
      await tester.tap(find.text('Media Server'));
      await tester.pumpAndSettle();
      expect(find.text('Media Server'), findsOneWidget);

      // Filter devices by name
      // Mobile view selects one saved device at a time instead of showing cards.

      // Open Setup Guide
      await tester.tap(find.byTooltip('Setup Guide'));
      await tester.pumpAndSettle();
      expect(find.text('How Wake-on-LAN Works'), findsOneWidget);
      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();

      // Settings: toggling and cancelling discards changes
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sync ARP Refresh with Wake'));
      await tester.pump();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Scroll to footer scan bar — it should still exist after cancelling Settings
      expect(find.text('Refresh ARP cache'), findsOneWidget);

      // Settings: toggling and saving hides manual scan bar
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sync ARP Refresh with Wake'));
      await tester.pump();
      await tester.tap(find.text('Save Settings'));
      await tester.pumpAndSettle();

      expect(find.text('Refresh ARP cache'), findsNothing);

      // Scroll back up to wake Workstation on mobile
      await tester.tap(find.text('Media Server'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Workstation').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.power_settings_new).last);
      await tester.pump();
      expect(wolService.wokenDevices.length, 1);
      expect(wolService.wokenDevices.first.name, 'Workstation');

      await tester.pump(const Duration(seconds: 6));
    },
  );

  testWidgets(
    'DiscoverModal suggests subnet broadcast and ConfirmDialog deletes',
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

      // Open Scan LAN modal
      await tester.tap(find.text('Scan LAN'));
      await tester.pumpAndSettle();

      expect(find.text('LOCAL NETWORK SCAN'), findsOneWidget);
      expect(find.text('192.168.1.50'), findsOneWidget);
      expect(find.textContaining('AA:BB:CC:DD:EE:FF'), findsOneWidget);

      await tester.tap(find.text('Select'));
      await tester.pumpAndSettle();

      // DeviceFormModal opens pre-filled with MAC and recommended subnet broadcast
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

      // Delete via DeviceCard menu + ConfirmDialog
      await tester.tap(find.byIcon(Icons.more_vert));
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
    'continuous window resizing across breakpoints causes zero exceptions',
    (WidgetTester tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final storage = MemoryLocalStorage();
      final deviceRepo = DeviceRepository(storage: storage);
      await deviceRepo.addDevice(
        name: 'Workstation',
        macAddress: 'D8:5E:D3:99:60:74',
        host: '192.168.1.255',
        port: 9,
        packetCount: 3,
        wakeMode: WakeMode.full,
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

      const sizes = <Size>[
        Size(260, 320),
        Size(390, 600),
        Size(479, 700),
        Size(480, 700),
        Size(679, 720),
        Size(680, 720),
        Size(1024, 768),
        Size(1280, 800),
        Size(1920, 1080),
        Size(1280, 600),
        Size(1280, 400),
        Size(1280, 260),
        Size(1280, 900),
        Size(900, 700),
        Size(700, 700),
        Size(500, 700),
        Size(320, 480),
        Size(260, 320),
      ];

      for (final size in sizes) {
        await tester.binding.setSurfaceSize(size);
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull, reason: 'Failed at $size');
      }

      await tester.pumpAndSettle();
      expect(find.text('Workstation'), findsOneWidget);
      expect(find.text('NAS'), findsNothing);

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      await tester.pumpAndSettle();
      expect(find.text('Workstation'), findsOneWidget);
      expect(find.text('NAS'), findsOneWidget);
    },
  );
}
