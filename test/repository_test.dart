import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wol/models/app_settings.dart';
import 'package:wol/models/wake_mode.dart';
import 'package:wol/repositories/device_repository.dart';
import 'package:wol/repositories/local_storage.dart';
import 'package:wol/repositories/settings_repository.dart';

void main() {
  group('Local persistence repositories', () {
    late Directory tempDir;
    late FileLocalStorage storage;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('wol_repo_test_');
      storage = FileLocalStorage(directory: tempDir);
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('DeviceRepository persists CRUD operations and wake fields', () async {
      final repo = DeviceRepository(storage: storage);
      expect(await repo.loadDevices(), isEmpty);

      final added = await repo.addDevice(
        name: 'homelab-nas',
        macAddress: 'd8:5e:d3:99:60:74',
        host: '192.168.1.255',
        port: 55559,
        internalPort: 9,
        packetCount: 3,
        wakeMode: WakeMode.full,
      );

      expect(added.macAddress, 'D8:5E:D3:99:60:74');
      expect(added.port, 55559);
      expect(added.internalPort, 9);
      expect(added.packetCount, 3);
      expect(added.wakeMode, WakeMode.full);

      final loaded = await repo.loadDevices();
      expect(loaded.length, 1);
      expect(loaded.first.name, 'homelab-nas');

      await repo.updateDevice(
        loaded.first.copyWith(name: 'nas-updated', port: 9),
      );
      final afterUpdate = await repo.loadDevices();
      expect(afterUpdate.first.name, 'nas-updated');
      expect(afterUpdate.first.port, 9);

      final wokenTime = DateTime(2026, 12, 13, 15, 30);
      final woken = await repo.recordWake(added.id, at: wokenTime);
      expect(woken?.lastWokenAt, wokenTime);
      expect((await repo.loadDevices()).first.lastWokenAt, wokenTime);
      expect(await repo.recordWake('missing-id'), isNull);

      await repo.deleteDevice(added.id);
      expect(await repo.loadDevices(), isEmpty);
    });

    test('SettingsRepository persists AppSettings', () async {
      final repo = SettingsRepository(storage: storage);
      final initial = await repo.loadSettings();
      expect(initial.syncArpWithWake, isFalse);
      // Fresh external settings match the script's default WOL_PORT.
      expect(initial.defaultPort, 55559);

      await repo.saveSettings(
        initial.copyWith(
          syncArpWithWake: true,
          defaultWakeMode: WakeMode.full,
          defaultPort: 55559,
          defaultPacketCount: 2,
          routerHost: 'http://192.168.1.1',
          routerUser: 'admin',
          routerPassword: 'pw',
          routerInsecureTls: true,
        ),
      );

      final reloaded = await repo.loadSettings();
      expect(reloaded.syncArpWithWake, isTrue);
      expect(reloaded.defaultWakeMode, WakeMode.full);
      expect(reloaded.defaultPort, 55559);
      expect(reloaded.defaultPacketCount, 2);
      expect(reloaded.routerHost, 'http://192.168.1.1');
      expect(reloaded.routerInsecureTls, isTrue);
    });

    test(
      'router section visibility persists separately from router settings',
      () async {
        final repo = SettingsRepository(storage: storage);
        expect(await repo.loadRouterSectionExpanded(), isFalse);

        await repo.saveRouterSectionExpanded(true);
        expect(await repo.loadRouterSectionExpanded(), isTrue);

        await repo.saveSettings(const AppSettings(routerHost: 'http://router'));
        expect(await repo.loadRouterSectionExpanded(), isTrue);

        await repo.saveRouterSectionExpanded(false);
        expect(await repo.loadRouterSectionExpanded(), isFalse);
        expect((await repo.loadSettings()).routerHost, 'http://router');
      },
    );

    test(
      'corrupt device JSON is reported without replacing stored data',
      () async {
        const corrupt = '[{"name":';
        await storage.writeString('devices', corrupt);
        final repo = DeviceRepository(storage: storage);

        await expectLater(repo.loadDevices(), throwsFormatException);
        expect(await storage.readString('devices'), corrupt);
      },
    );
  });
}
