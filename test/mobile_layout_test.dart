import 'package:flutter/foundation.dart';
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
import 'package:wol/screens/device_form_page.dart';
import 'package:wol/screens/settings_page.dart';
import 'package:wol/services/network_discovery_service.dart';
import 'package:wol/services/wol_service.dart';
import 'package:wol/theme/app_theme.dart';
import 'package:wol/widgets/arp_refresh_bar.dart';
import 'package:wol/widgets/one_ui_components.dart';
import 'package:wol/widgets/wol_button.dart';
import 'package:wol/widgets/wol_input.dart';

class _StubWolService extends WolService {
  @override
  Future<WolTransmissionResult> wakeDevice(
    Device device, {
    required AppSettings settings,
  }) async {
    return WolTransmissionResult(
      macAddress: device.macAddress,
      targetHost: device.host,
      resolvedAddress: device.host,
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
  testWidgets(
    'ArpRefreshBar keeps Refresh button inline with title and description on narrow mobile widths',
    (WidgetTester tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final width in const [360.0, 390.0, 412.0, 600.0]) {
        await tester.binding.setSurfaceSize(Size(width, 800));
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ArpRefreshBar(onRefresh: () async {}),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final titleRect = tester.getRect(find.text('Refresh ARP cache'));
        final descRect = tester.getRect(
          find.text(
            'Update the local address cache to help wake devices on your network.',
          ),
        );
        final buttonRect = tester.getRect(find.byType(WolButton));
        final barRect = tester.getRect(find.byType(ArpRefreshBar));

        expect(
          buttonRect.left,
          greaterThanOrEqualTo(titleRect.right),
          reason: 'Refresh button should sit to the right of title at $width',
        );
        expect(
          buttonRect.top,
          lessThan(descRect.bottom),
          reason: 'Refresh button must not stack below description at $width',
        );
        expect(
          buttonRect.height,
          36,
          reason: 'Refresh button should stay compact at $width',
        );
        if (width >= 600.0) {
          expect(
            barRect.height,
            lessThanOrEqualTo(96),
            reason: 'ArpRefreshBar should remain compact at $width',
          );
        }
        expect(tester.takeException(), isNull);
      }

      // Extreme narrow width must not overflow
      await tester.binding.setSurfaceSize(const Size(260, 480));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ArpRefreshBar(
                onRefresh: () async {},
                lastRefreshedAt: DateTime(2026, 12, 19, 12, 0),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'component container heights match between Android mobile and narrow Windows',
    (WidgetTester tester) async {
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
        tester.binding.setSurfaceSize(null);
      });

      Future<Map<String, double>> measureFor(TargetPlatform platform) async {
        debugDefaultTargetPlatformOverride = platform;
        await tester.binding.setSurfaceSize(const Size(390, 844));

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: const [
                      OneUiBadge(label: 'LAN'),
                      SizedBox(width: 8),
                      WolButton(onPressed: null, child: Text('Normal')),
                      SizedBox(width: 8),
                      WolButton(
                        size: WolButtonSize.sm,
                        onPressed: null,
                        child: Text('Small'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  OneUiSegmentedControl<bool>(
                    options: const [
                      OneUiSegmentOption(value: true, label: 'LAN'),
                      OneUiSegmentOption(value: false, label: 'WAN'),
                    ],
                    value: true,
                    onChanged: (_) {},
                  ),
                  const SizedBox(height: 12),
                  const WolInput(label: 'Host', placeholder: '192.168.1.1'),
                  const SizedBox(height: 12),
                  OneUiGroupedCard(
                    children: [
                      OneUiListRow(
                        leadingIcon: Icons.info_outline_rounded,
                        title: 'Version',
                        trailing: const Text('v1.0.0'),
                      ),
                      OneUiListRow(
                        leadingIcon: Icons.verified_user_outlined,
                        title: 'Self-signed TLS',
                        trailing: OneUiSwitch(
                          value: true,
                          onChanged: (_) {},
                          semanticsLabel: 'Self-signed TLS',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              bottomNavigationBar: OneUiBottomActionBar(
                children: [
                  WolButton(
                    variant: WolButtonVariant.secondary,
                    onPressed: () {},
                    child: const Text('Cancel'),
                  ),
                  WolButton(onPressed: () {}, child: const Text('Save')),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        return {
          'badge': tester.getSize(find.byType(OneUiBadge)).height,
          'normalBtn': tester.getSize(find.byType(WolButton).at(0)).height,
          'smBtn': tester.getSize(find.byType(WolButton).at(1)).height,
          'segmented': tester
              .getSize(find.byType(OneUiSegmentedControl<bool>))
              .height,
          'input': tester.getSize(find.byType(WolInput)).height,
          'singleRow': tester.getSize(find.byType(OneUiListRow).at(0)).height,
          'switch': tester.getSize(find.byType(OneUiSwitch)).height,
          'bottomBar': tester
              .getSize(find.byType(OneUiBottomActionBar))
              .height,
        };
      }

      final windowsMetrics = await measureFor(TargetPlatform.windows);
      final androidMetrics = await measureFor(TargetPlatform.android);

      expect(androidMetrics, windowsMetrics);
      expect(androidMetrics['badge']!, lessThanOrEqualTo(28));
      expect(androidMetrics['normalBtn'], 40);
      expect(androidMetrics['smBtn'], 36);
      expect(androidMetrics['segmented']!, lessThanOrEqualTo(40));
      expect(androidMetrics['switch']!, lessThanOrEqualTo(42));
      expect(androidMetrics['singleRow']!, lessThanOrEqualTo(52));
      expect(androidMetrics['bottomBar']!, lessThanOrEqualTo(66));
    },
  );

  testWidgets(
    'Android dashboard, SettingsPage, and DeviceFormPage render cleanly without overflow across mobile sizes',
    (WidgetTester tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
        tester.binding.setSurfaceSize(null);
      });

      final storage = MemoryLocalStorage();
      final deviceRepo = DeviceRepository(storage: storage);
      await deviceRepo.addDevice(
        name: 'Workstation',
        macAddress: 'D8:5E:D3:99:60:74',
        host: '192.168.1.255',
        port: 9,
      );
      final settingsRepo = SettingsRepository(storage: storage);

      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            padding: EdgeInsets.only(top: 36, bottom: 24),
          ),
          child: WolApp(
            deviceRepository: deviceRepo,
            settingsRepository: settingsRepo,
            wolService: _StubWolService(),
            discoveryService: _StubDiscoveryService(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Refresh ARP cache'), findsOneWidget);
      final refreshBtnRect = tester.getRect(
        find.widgetWithText(WolButton, 'Refresh'),
      );
      final refreshTitleRect = tester.getRect(find.text('Refresh ARP cache'));
      expect(refreshBtnRect.left, greaterThanOrEqualTo(refreshTitleRect.right));

      // NavigationBar height should stay compact (64 + 24 bottom inset = 88)
      expect(tester.getSize(find.byType(NavigationBar)).height, 88);

      // Navigate to Settings via NavigationBar label
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsPage), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Navigate to Add Device page
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.byType(DeviceFormPage), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Verify Android-only Updates card inside SettingsPage renders compactly
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            padding: EdgeInsets.only(top: 36, bottom: 24),
          ),
          child: MaterialApp(
            theme: AppTheme.light(),
            home: SettingsPage(
              initialSettings: const AppSettings(),
              onSave: (_) async {},
              onCheckForUpdates: () async {},
              showUpdateChecker: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Check for Updates'), findsOneWidget);
      expect(
        tester.getSize(find.widgetWithText(WolButton, 'Check')).height,
        36,
      );
      expect(tester.takeException(), isNull);

      // Resize across Android mobile and tablet sizes with system insets
      for (final size in const [
        Size(320, 568),
        Size(360, 780),
        Size(390, 844),
        Size(412, 915),
        Size(680, 720),
        Size(1024, 768),
      ]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: size,
              padding: const EdgeInsets.only(top: 36, bottom: 24),
            ),
            child: WolApp(
              deviceRepository: deviceRepo,
              settingsRepository: settingsRepo,
              wolService: _StubWolService(),
              discoveryService: _StubDiscoveryService(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Overflow at $size');
      }
    },
  );
}
