import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:wol/repositories/device_repository.dart';
import 'package:wol/repositories/local_storage.dart';
import 'package:wol/repositories/settings_repository.dart';
import 'package:wol/screens/dashboard_screen.dart';
import 'package:wol/services/network_discovery_service.dart';
import 'package:wol/services/wol_service.dart';
import 'package:wol/theme/app_theme.dart';
import 'package:wol/widgets/toast_overlay.dart';

void main() {
  late DeviceRepository deviceRepository;
  late SettingsRepository settingsRepository;
  late ToastController toastController;

  setUp(() {
    final storage = MemoryLocalStorage();
    deviceRepository = DeviceRepository(storage: storage);
    settingsRepository = SettingsRepository(storage: storage);
    toastController = ToastController();
  });

  tearDown(() {
    toastController.dispose();
  });

  Future<void> pumpDashboard(WidgetTester tester, {Size? size}) async {
    if (size != null) {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
    }

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: DashboardScreen(
          deviceRepository: deviceRepository,
          settingsRepository: settingsRepository,
          wolService: WolService(),
          discoveryService: NetworkDiscoveryService(),
          toastController: toastController,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> selectTab(WidgetTester tester, String label) async {
    final navigationBar = find.byType(NavigationBar);
    await tester.tap(
      find.descendant(of: navigationBar, matching: find.text(label)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('tabs share a persistent bar and preserve Settings state', (
    tester,
  ) async {
    await pumpDashboard(tester, size: const Size(390, 844));
    expect(find.byType(NavigationBar), findsOneWidget);

    await selectTab(tester, 'Settings');
    expect(find.text('Router integration'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );

    final segmentedControl = find.byType(SegmentedButton<bool>);
    await tester.tap(
      find.descendant(of: segmentedControl, matching: find.text('LAN')),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<SegmentedButton<bool>>(segmentedControl).selected, {
      true,
    });

    await selectTab(tester, 'Devices');
    expect(find.text('No saved devices yet'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );

    await selectTab(tester, 'Settings');
    expect(tester.widget<SegmentedButton<bool>>(segmentedControl).selected, {
      true,
    });
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
  });

  testWidgets('Settings scrolls above the fixed navigation bar', (
    tester,
  ) async {
    await pumpDashboard(tester, size: const Size(390, 640));
    await selectTab(tester, 'Settings');

    final navigationBar = find.byType(NavigationBar);
    final initialBarRect = tester.getRect(navigationBar);
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();

    expect(find.text('Application version'), findsOneWidget);
    expect(tester.getRect(navigationBar), initialBarRect);
    expect(tester.widget<NavigationBar>(navigationBar).selectedIndex, 1);
  });

  testWidgets(
    'mobile navigation fits a narrow screen and secondary pages pop',
    (tester) async {
      await pumpDashboard(tester, size: const Size(320, 560));
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('Add First Device'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add First Device'));
      await tester.pumpAndSettle();
      expect(find.text('New Device'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('No saved devices yet'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        0,
      );

      await selectTab(tester, 'Settings');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('No saved devices yet'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
