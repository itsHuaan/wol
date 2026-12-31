import '../models/device.dart';
import 'local_storage.dart';

class DeviceRepository {
  DeviceRepository({LocalStorage? storage})
    : _storage = storage ?? FileLocalStorage();

  static const String _storageKey = 'devices';
  static const String _selectedDeviceStorageKey = 'selected_device_id';
  static int _idCounter = 0;

  final LocalStorage _storage;
  bool _loadFailed = false;

  Future<List<Device>> loadDevices() async {
    try {
      final rawList = await _storage.readJsonList(_storageKey);
      if (rawList != null &&
          rawList.any((entry) => entry is! Map<String, dynamic>)) {
        throw const FormatException(
          'Stored device list contains invalid data.',
        );
      }
      final devices = rawList == null
          ? <Device>[]
          : rawList.cast<Map<String, dynamic>>().map(Device.fromJson).toList();
      _loadFailed = false;
      return devices;
    } catch (_) {
      _loadFailed = true;
      rethrow;
    }
  }

  Future<void> saveDevices(List<Device> devices) async {
    if (_loadFailed) {
      throw StateError(
        'Devices could not be read; refusing to overwrite them.',
      );
    }
    await loadDevices();
    await _storage.withExclusiveLock(_storageKey, () => _writeDevices(devices));
  }

  Future<void> mergeDevices(List<Device> imported) async {
    if (_loadFailed) {
      throw StateError(
        'Devices could not be read; refusing to overwrite them.',
      );
    }
    await _storage.withExclusiveLock(_storageKey, () async {
      final merged = <String, Device>{
        for (final device in await loadDevices()) device.id: device,
      };
      for (final device in imported) {
        merged[device.id] = device;
      }
      await _writeDevices(merged.values.toList());
    });
  }

  Future<void> _writeDevices(List<Device> devices) async {
    await _storage.writeJson(
      _storageKey,
      devices.map((device) => device.toJson()).toList(),
    );
  }

  Future<String?> loadSelectedDeviceId() {
    return _storage.readString(_selectedDeviceStorageKey);
  }

  Future<void> saveSelectedDeviceId(String? deviceId) async {
    if (deviceId == null) {
      await _storage.remove(_selectedDeviceStorageKey);
    } else {
      await _storage.writeString(_selectedDeviceStorageKey, deviceId);
    }
  }

  Future<Device> addDevice({
    required String name,
    required String macAddress,
    required String host,
    required int port,
    int? internalPort,
    int packetCount = 1,
    bool internalNetwork = false,
  }) async {
    return _storage.withExclusiveLock(_storageKey, () async {
      final devices = await loadDevices();
      final now = DateTime.now();
      final created = Device(
        id: _generateId(now, devices),
        name: name.trim(),
        macAddress: macAddress.trim().toUpperCase(),
        host: host.trim().isEmpty ? '255.255.255.255' : host.trim(),
        port: port,
        internalPort: internalPort,
        packetCount: packetCount < 1 ? 1 : packetCount,
        internalNetwork: internalNetwork,
        createdAt: now,
        updatedAt: now,
      );
      devices.add(created);
      await _writeDevices(devices);
      return created;
    });
  }

  Future<Device> updateDevice(Device updated) async {
    return _storage.withExclusiveLock(_storageKey, () async {
      final devices = await loadDevices();
      final idx = devices.indexWhere((device) => device.id == updated.id);
      if (idx == -1) {
        throw StateError('Device ${updated.id} not found');
      }
      final saved = updated.copyWith(
        name: updated.name.trim(),
        macAddress: updated.macAddress.trim().toUpperCase(),
        host: updated.host.trim().isEmpty
            ? '255.255.255.255'
            : updated.host.trim(),
        lastWokenAt: devices[idx].lastWokenAt,
        updatedAt: DateTime.now(),
      );
      devices[idx] = saved;
      await _writeDevices(devices);
      return saved;
    });
  }

  Future<void> deleteDevice(String deviceId) async {
    await _storage.withExclusiveLock(_storageKey, () async {
      final devices = await loadDevices();
      devices.removeWhere((device) => device.id == deviceId);
      await _writeDevices(devices);
    });
  }

  /// Persists the most recent wake packet dispatch timestamp without altering
  /// edit metadata (`updatedAt`).
  Future<Device?> recordWake(String deviceId, {DateTime? at}) async {
    return _storage.withExclusiveLock(_storageKey, () async {
      final devices = await loadDevices();
      final idx = devices.indexWhere((device) => device.id == deviceId);
      if (idx == -1) return null;
      final saved = devices[idx].copyWith(lastWokenAt: at ?? DateTime.now());
      devices[idx] = saved;
      await _writeDevices(devices);
      return saved;
    });
  }

  String _generateId(DateTime now, Iterable<Device> existing) {
    final existingIds = existing.map((d) => d.id).toSet();
    var candidate = '${now.microsecondsSinceEpoch}_${_idCounter++}';
    while (existingIds.contains(candidate)) {
      candidate = '${now.microsecondsSinceEpoch}_${_idCounter++}';
    }
    return candidate;
  }
}
