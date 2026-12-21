import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:wol/main.dart';
import 'package:wol/models/app_settings.dart';
import 'package:wol/repositories/device_repository.dart';
import 'package:wol/repositories/local_storage.dart';
import 'package:wol/repositories/settings_repository.dart';
import 'package:wol/screens/dashboard_screen.dart';
import 'package:wol/services/network_discovery_service.dart';
import 'package:wol/services/wol_service.dart';
import 'package:wol/theme/app_theme.dart';
import 'package:wol/widgets/one_ui_components.dart';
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

  testWidgets(
    'theme and security auto-save while router actions appear only on edit',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        WolApp(
          deviceRepository: deviceRepository,
          settingsRepository: settingsRepository,
          wolService: WolService(),
          discoveryService: NetworkDiscoveryService(),
        ),
      );
      await tester.pumpAndSettle();

      await selectTab(tester, 'Settings');

      final themeHeader = find.text('Theme');
      final routerHeader = find.text('Router integration');
      expect(themeHeader, findsOneWidget);
      expect(routerHeader, findsOneWidget);
      expect(
        tester.getTopLeft(themeHeader).dy,
        lessThan(tester.getTopLeft(routerHeader).dy),
      );

      final themeSelector = find.byType(SegmentedButton<AppThemeMode>);
      expect(themeSelector, findsOneWidget);
      expect(
        tester.widget<SegmentedButton<AppThemeMode>>(themeSelector).selected,
        {AppThemeMode.system},
      );
      expect(
        find.descendant(of: themeSelector, matching: find.text('Device')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: themeSelector, matching: find.text('Dark')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: themeSelector, matching: find.text('Light')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: themeSelector,
          matching: find.byIcon(Icons.brightness_auto_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: themeSelector,
          matching: find.byIcon(Icons.dark_mode_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: themeSelector,
          matching: find.byIcon(Icons.light_mode_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.ancestor(of: themeSelector, matching: find.byType(OneUiCard)),
        findsOneWidget,
      );

      // No bottom action bar or router Save/Cancel buttons until edited.
      expect(find.byType(OneUiBottomActionBar), findsNothing);
      expect(find.text('Save'), findsNothing);
      expect(find.text('Cancel'), findsNothing);

      // Selecting Dark updates immediately and auto-saves.
      await tester.tap(
        find.descendant(of: themeSelector, matching: find.text('Dark')),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.dark,
      );
      expect(
        (await settingsRepository.loadSettings()).themeMode,
        AppThemeMode.dark,
      );
      final liveOverlay = tester
          .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
            find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
          )
          .value;
      expect(liveOverlay.statusBarIconBrightness, Brightness.light);
      expect(liveOverlay.systemNavigationBarIconBrightness, Brightness.light);

      // Security switch auto-saves immediately too.
      final tlsSwitch = find.byType(Switch);
      await tester.ensureVisible(tlsSwitch);
      await tester.pumpAndSettle();
      await tester.tap(tlsSwitch);
      await tester.pumpAndSettle();
      expect(
        (await settingsRepository.loadSettings()).routerInsecureTls,
        isTrue,
      );

      // Restarting restores auto-saved theme and security settings.
      await tester.pumpWidget(
        WolApp(
          key: UniqueKey(),
          deviceRepository: deviceRepository,
          settingsRepository: settingsRepository,
          wolService: WolService(),
          discoveryService: NetworkDiscoveryService(),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.dark,
      );

      await selectTab(tester, 'Settings');
      expect(
        tester.widget<SegmentedButton<AppThemeMode>>(themeSelector).selected,
        {AppThemeMode.dark},
      );
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      expect(find.text('Save'), findsNothing);
      expect(find.text('Cancel'), findsNothing);

      // Editing a router field reveals Save/Cancel inside the Router card.
      final routerCard = find
          .ancestor(
            of: find.byType(SegmentedButton<bool>),
            matching: find.byType(OneUiCard),
          )
          .first;
      final timeoutField = find.descendant(
        of: routerCard,
        matching: find.byType(TextField).at(1),
      );
      await tester.enterText(timeoutField, '25');
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: routerCard, matching: find.text('Save')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: routerCard, matching: find.text('Cancel')),
        findsOneWidget,
      );

      // Reverting back to original value hides Save/Cancel again.
      await tester.enterText(timeoutField, '10');
      await tester.pumpAndSettle();
      expect(find.text('Save'), findsNothing);
      expect(find.text('Cancel'), findsNothing);

      // Cancel discards unsaved router edits and hides Save/Cancel.
      await tester.enterText(timeoutField, '30');
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: routerCard, matching: find.text('Cancel')),
      );
      await tester.pumpAndSettle();
      expect(
        (await settingsRepository.loadSettings()).requestTimeoutSeconds,
        10,
      );
      expect(find.text('Save'), findsNothing);
      expect(find.text('Cancel'), findsNothing);

      // Save persists router edits while keeping Settings open and preserving
      // auto-saved Theme and Security settings.
      await tester.enterText(timeoutField, '20');
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: themeSelector, matching: find.text('Light')),
      );
      await tester.pumpAndSettle();
      expect(
        (await settingsRepository.loadSettings()).themeMode,
        AppThemeMode.light,
      );
      expect(
        (await settingsRepository.loadSettings()).requestTimeoutSeconds,
        10,
      );
      expect(find.text('Save'), findsOneWidget);

      await tester.tap(
        find.descendant(of: routerCard, matching: find.text('Save')),
      );
      await tester.pumpAndSettle();
      final saved = await settingsRepository.loadSettings();
      expect(saved.requestTimeoutSeconds, 20);
      expect(saved.themeMode, AppThemeMode.light);
      expect(saved.routerInsecureTls, isTrue);
      expect(find.text('Router integration'), findsOneWidget);
      expect(find.text('Save'), findsNothing);
      expect(find.text('Cancel'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
